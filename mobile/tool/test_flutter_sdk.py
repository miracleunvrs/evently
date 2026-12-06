import hashlib
from pathlib import Path
import tempfile
import unittest
from flutter_sdk import verify_archive


class SdkIntegrityTest(unittest.TestCase):
    def test_verified_bytes_are_accepted_and_modified_bytes_are_rejected(self):
        with tempfile.TemporaryDirectory() as root:
            archive = Path(root) / 'sdk.zip'
            archive.write_bytes(b'official fixture')
            digest = hashlib.sha256(b'official fixture').hexdigest()
            verify_archive(archive, digest)
            archive.write_bytes(b'modified bytes')
            with self.assertRaisesRegex(RuntimeError, 'Контрольная сумма'):
                verify_archive(archive, digest)


if __name__ == '__main__':
    unittest.main()
