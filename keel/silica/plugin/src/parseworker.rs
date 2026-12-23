// SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
// SPDX-License-Identifier: MIT

//! The background worker `LinkParser` (`crate::linkparser`) parses on: one
//! thread, started on the first job, and a queue that holds at most one
//! job per key (one key per parser). A newer job for a key replaces the one
//! still waiting, so the queue never grows past the number of live parsers,
//! and an outdated parse never starts. `Ticket` is the generation check a
//! job makes before and during its parse, so a parse made outdated while it
//! runs stops early and its result is dropped. Dropping the worker stops it:
//! waiting jobs are dropped, a running one ends, and the thread is joined.
//!
//! Plain Rust, no Qt: unit-tested with `cargo test`.

use std::collections::VecDeque;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Condvar, Mutex, MutexGuard, PoisonError};
use std::thread::JoinHandle;

/// A unit of work for the worker.
pub type Job = Box<dyn FnOnce() + Send + 'static>;

/// One generation of a parser's text: current until the parser's
/// generation counter moves on (a newer text, or the parser is gone).
#[derive(Clone)]
pub struct Ticket {
    counter: Arc<AtomicU64>,
    generation: u64,
}

impl Ticket {
    /// Moves `counter` to a new generation and returns its ticket; every
    /// earlier ticket of `counter` is outdated from now on.
    pub fn next(counter: &Arc<AtomicU64>) -> Self {
        let generation = counter.fetch_add(1, Ordering::AcqRel).wrapping_add(1);
        Self {
            counter: Arc::clone(counter),
            generation,
        }
    }

    pub fn generation(&self) -> u64 {
        self.generation
    }

    pub fn is_current(&self) -> bool {
        self.counter.load(Ordering::Acquire) == self.generation
    }
}

/// Runs `parse` for `ticket` unless it is already outdated; `parse` gets a
/// "cancelled?" check for the ticket. `None`: outdated (before or during the
/// parse), so the result is dropped.
pub fn run_current<T>(
    ticket: &Ticket,
    parse: impl FnOnce(&dyn Fn() -> bool) -> Option<T>,
) -> Option<T> {
    if !ticket.is_current() {
        return None;
    }
    let cancelled = || !ticket.is_current();
    let result = parse(&cancelled)?;
    ticket.is_current().then_some(result)
}

struct Entry {
    key: u64,
    job: Job,
}

#[derive(Default)]
struct State {
    queue: VecDeque<Entry>,
    shutdown: bool,
    threads_started: usize,
}

#[derive(Default)]
struct Shared {
    state: Mutex<State>,
    wake: Condvar,
}

impl Shared {
    fn lock(&self) -> MutexGuard<'_, State> {
        self.state.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// One background thread with a latest-job-per-key queue.
pub struct Worker {
    name: &'static str,
    shared: Arc<Shared>,
    handle: Mutex<Option<JoinHandle<()>>>,
}

impl Worker {
    /// A stopped worker: its thread starts with the first job.
    pub fn new(name: &'static str) -> Self {
        Self {
            name,
            shared: Arc::new(Shared::default()),
            handle: Mutex::new(None),
        }
    }

    /// Queues `job` for `key`, replacing the job for `key` still waiting
    /// (it never runs). If the thread cannot be started, runs `job` here.
    pub fn submit(&self, key: u64, job: Job) {
        let mut handle = self.handle.lock().unwrap_or_else(PoisonError::into_inner);
        {
            let mut state = self.shared.lock();
            if state.shutdown {
                return;
            }
            if let Some(waiting) = state.queue.iter_mut().find(|e| e.key == key) {
                waiting.job = job;
            } else {
                state.queue.push_back(Entry { key, job });
            }
        }
        self.shared.wake.notify_one();
        if handle.is_some() {
            return;
        }
        let shared = Arc::clone(&self.shared);
        match std::thread::Builder::new()
            .name(self.name.to_owned())
            .spawn(move || serve(&shared))
        {
            Ok(started) => {
                *handle = Some(started);
                self.shared.lock().threads_started += 1;
            }
            Err(_) => {
                // No thread to be had: run the waiting jobs inline.
                drop(handle);
                while let Some(entry) = self.shared.lock().queue.pop_front() {
                    run(entry.job);
                }
            }
        }
    }

    /// Drops the job still waiting for `key`, if any.
    pub fn cancel(&self, key: u64) {
        self.shared.lock().queue.retain(|e| e.key != key);
    }

    /// Jobs waiting (not running).
    pub fn pending(&self) -> usize {
        self.shared.lock().queue.len()
    }

    /// Threads this worker has started (0 or 1).
    pub fn threads_started(&self) -> usize {
        self.shared.lock().threads_started
    }
}

impl Drop for Worker {
    fn drop(&mut self) {
        {
            let mut state = self.shared.lock();
            state.shutdown = true;
            state.queue.clear();
        }
        self.shared.wake.notify_all();
        let handle = self
            .handle
            .get_mut()
            .unwrap_or_else(PoisonError::into_inner)
            .take();
        if let Some(handle) = handle {
            if handle.thread().id() != std::thread::current().id() {
                handle.join().ok();
            }
        }
    }
}

fn run(job: Job) {
    // A panicking job must not take the worker down with it.
    catch_unwind(AssertUnwindSafe(job)).ok();
}

fn serve(shared: &Shared) {
    loop {
        let job = {
            let mut state = shared.lock();
            loop {
                if state.shutdown {
                    return;
                }
                if let Some(entry) = state.queue.pop_front() {
                    break entry.job;
                }
                state = shared
                    .wake
                    .wait(state)
                    .unwrap_or_else(PoisonError::into_inner);
            }
        };
        run(job);
    }
}

#[cfg(test)]
mod tests {
    use super::{run_current, Ticket, Worker};
    use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
    use std::sync::{mpsc, Arc, Mutex};
    use std::time::Duration;

    const WAIT: Duration = Duration::from_secs(5);

    /// Blocks the worker until the returned sender sends (or drops).
    fn gate(worker: &Worker, key: u64) -> (mpsc::Sender<()>, mpsc::Receiver<()>) {
        let (release, wait) = mpsc::channel::<()>();
        let (started_tx, started) = mpsc::channel::<()>();
        worker.submit(
            key,
            Box::new(move || {
                started_tx.send(()).ok();
                wait.recv_timeout(WAIT).ok();
            }),
        );
        (release, started)
    }

    #[test]
    fn many_texts_use_at_most_one_thread() {
        let worker = Worker::new("test-parse");
        assert_eq!(worker.threads_started(), 0, "no thread before the first job");
        let (done_tx, done) = mpsc::channel::<std::thread::ThreadId>();
        for key in 0..200 {
            let tx = done_tx.clone();
            worker.submit(
                key,
                Box::new(move || {
                    tx.send(std::thread::current().id()).ok();
                }),
            );
        }
        let ids: Vec<_> = (0..200)
            .map(|_| done.recv_timeout(WAIT).expect("every job runs"))
            .collect();
        assert_eq!(worker.threads_started(), 1);
        assert!(ids.iter().all(|id| *id == ids[0]), "all on one thread");
        assert_ne!(ids[0], std::thread::current().id());
    }

    #[test]
    fn last_text_for_a_parser_wins() {
        let worker = Worker::new("test-parse");
        let (release, started) = gate(&worker, 0);
        started.recv_timeout(WAIT).expect("gate runs");
        let ran = Arc::new(Mutex::new(Vec::new()));
        for n in 0..10 {
            let ran = Arc::clone(&ran);
            worker.submit(1, Box::new(move || ran.lock().expect("lock").push(n)));
        }
        assert_eq!(worker.pending(), 1, "one waiting job per parser");
        let (done_tx, done) = mpsc::channel::<()>();
        worker.submit(
            2,
            Box::new(move || {
                done_tx.send(()).ok();
            }),
        );
        release.send(()).ok();
        done.recv_timeout(WAIT).expect("queue drains");
        assert_eq!(*ran.lock().expect("lock"), vec![9]);
    }

    #[test]
    fn cancel_drops_the_waiting_job() {
        let worker = Worker::new("test-parse");
        let (release, started) = gate(&worker, 0);
        started.recv_timeout(WAIT).expect("gate runs");
        let ran = Arc::new(AtomicBool::new(false));
        let flag = Arc::clone(&ran);
        worker.submit(1, Box::new(move || flag.store(true, Ordering::SeqCst)));
        worker.cancel(1);
        assert_eq!(worker.pending(), 0);
        let (done_tx, done) = mpsc::channel::<()>();
        worker.submit(
            2,
            Box::new(move || {
                done_tx.send(()).ok();
            }),
        );
        release.send(()).ok();
        done.recv_timeout(WAIT).expect("queue drains");
        assert!(!ran.load(Ordering::SeqCst));
    }

    #[test]
    fn shutdown_joins_the_thread() {
        let worker = Worker::new("test-parse");
        let finished = Arc::new(AtomicBool::new(false));
        let skipped = Arc::new(AtomicBool::new(true));
        let (started_tx, started) = mpsc::channel::<()>();
        let flag = Arc::clone(&finished);
        worker.submit(
            0,
            Box::new(move || {
                started_tx.send(()).ok();
                std::thread::sleep(Duration::from_millis(100));
                flag.store(true, Ordering::SeqCst);
            }),
        );
        started.recv_timeout(WAIT).expect("job starts");
        let flag = Arc::clone(&skipped);
        worker.submit(1, Box::new(move || flag.store(false, Ordering::SeqCst)));
        drop(worker);
        assert!(finished.load(Ordering::SeqCst), "drop waited for the running job");
        assert!(skipped.load(Ordering::SeqCst), "a waiting job never runs after drop");
        // The thread is gone: nothing still holds the job's captures.
        assert_eq!(Arc::strong_count(&finished), 1);
        assert_eq!(Arc::strong_count(&skipped), 1);
    }

    #[test]
    fn a_panicking_job_keeps_the_worker() {
        let worker = Worker::new("test-parse");
        worker.submit(0, Box::new(|| panic!("bad job")));
        let (done_tx, done) = mpsc::channel::<()>();
        worker.submit(
            1,
            Box::new(move || {
                done_tx.send(()).ok();
            }),
        );
        done.recv_timeout(WAIT).expect("still serving");
        assert_eq!(worker.threads_started(), 1);
    }

    #[test]
    fn outdated_ticket_never_parses() {
        let counter = Arc::new(AtomicU64::new(0));
        let old = Ticket::next(&counter);
        let new = Ticket::next(&counter);
        assert!(!old.is_current());
        assert!(new.is_current());
        assert_ne!(old.generation(), new.generation());
        let mut called = false;
        let out = run_current(&old, |_| {
            called = true;
            Some(1)
        });
        assert_eq!(out, None);
        assert!(!called, "skipped before it starts");
        assert_eq!(run_current(&new, |_| Some(2)), Some(2));
    }

    #[test]
    fn ticket_outdated_during_parse_drops_the_result() {
        let counter = Arc::new(AtomicU64::new(0));
        let ticket = Ticket::next(&counter);
        let out = run_current(&ticket, |cancelled| {
            assert!(!cancelled());
            Ticket::next(&counter);
            assert!(cancelled(), "the parse sees it is outdated");
            Some("stale")
        });
        assert_eq!(out, None);
    }
}
