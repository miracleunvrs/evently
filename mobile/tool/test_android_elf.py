import struct
import tempfile
from pathlib import Path
import unittest
import zipfile

from check_android_elf import inspect_archive


class NativeAlignmentTests(unittest.TestCase):
    def archive_result(self, alignment):
        elf = bytearray(120)
        elf[:6] = b'\x7fELF\x02\x01'
        struct.pack_into('<Q', elf, 32, 64)
        struct.pack_into('<HH', elf, 54, 56, 1)
        struct.pack_into('<I', elf, 64, 1)
        struct.pack_into('<Q', elf, 112, alignment)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'test.apk'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('lib/arm64-v8a/libcamera.so', elf)
            return inspect_archive(path)[1]

    def test_legacy_camera_library_is_rejected(self):
        self.assertEqual(self.archive_result(4096), ['lib/arm64-v8a/libcamera.so'])

    def test_16k_library_passes(self):
        self.assertEqual(self.archive_result(16384), [])


if __name__ == '__main__':
    unittest.main()
