# SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
# SPDX-License-Identifier: MIT
#
# Writes square-wide.png, square-tall.png and square-exif6.jpg here:
#   /usr/bin/python3 make-square.py .
# Test pictures for tst_silicasquare.qml (Keel's own, generated).
import sys
from PySide6.QtGui import QImage, QColor, QImageWriter, QPainter
from PySide6.QtCore import Qt
d = sys.argv[1]
# 30 x 10: red | green | blue thirds; the centred square is green.
im = QImage(30, 10, QImage.Format_RGB32)
p = QPainter(im)
p.fillRect(0, 0, 10, 10, QColor('red')); p.fillRect(10, 0, 10, 10, QColor('lime')); p.fillRect(20, 0, 10, 10, QColor('blue'))
p.end(); im.save(d + '/square-wide.png')
# 10 x 30, the same thirds from the top.
im = QImage(10, 30, QImage.Format_RGB32)
p = QPainter(im)
p.fillRect(0, 0, 10, 10, QColor('red')); p.fillRect(0, 10, 10, 10, QColor('lime')); p.fillRect(0, 20, 10, 10, QColor('blue'))
p.end(); im.save(d + '/square-tall.png')
# 64 x 32 JPEG stored sideways, EXIF orientation 6 (rotate 90 clockwise):
# the raw centre square is red on the left and blue on the right, so shown
# upright it is red at the top and blue at the bottom.
im = QImage(64, 32, QImage.Format_RGB32)
im.fill(QColor('white'))
p = QPainter(im)
p.fillRect(16, 0, 16, 32, QColor('red')); p.fillRect(32, 0, 16, 32, QColor('blue'))
p.end()
import struct
from PySide6.QtCore import QBuffer, QByteArray, QIODevice
ba = QByteArray(); buf = QBuffer(ba); buf.open(QIODevice.WriteOnly)
im.save(buf, 'JPG', 100)
jpg = bytes(ba)
# Minimal EXIF APP1: one IFD0 entry, Orientation (0x0112) = 6.
tiff = b'MM\x00\x2a' + struct.pack('>I', 8) + struct.pack('>H', 1) \
    + struct.pack('>HHIHH', 0x0112, 3, 1, 6, 0) + struct.pack('>I', 0)
app1 = b'Exif\x00\x00' + tiff
open(d + '/square-exif6.jpg', 'wb').write(jpg[:2] + b'\xff\xe1' + struct.pack('>H', len(app1) + 2) + app1 + jpg[2:])
