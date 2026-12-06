import os
from pathlib import Path
import subprocess
import tempfile
import unittest


class AndroidBuildRetryTests(unittest.TestCase):
    def run_build(self, message):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            counter = root / 'attempts'
            flutter = root / 'flutter'
            flutter.write_text(
                '#!/bin/bash\n'
                'echo attempt >> "$EVENTLY_TEST_COUNTER"\n'
                'if [ "$(wc -l < "$EVENTLY_TEST_COUNTER")" -eq 1 ]; then\n'
                '  echo "$EVENTLY_TEST_FAILURE"\n'
                '  exit 1\n'
                'fi\n'
                'exit 0\n'
            )
            flutter.chmod(0o755)
            sleep = root / 'sleep'
            sleep.write_text('#!/bin/bash\nexit 0\n')
            sleep.chmod(0o755)
            environment = dict(os.environ, PATH=f'{root}:{os.environ["PATH"]}',
                               EVENTLY_TEST_COUNTER=str(counter),
                               EVENTLY_TEST_FAILURE=message)
            result = subprocess.run(
                ['bash', str(Path(__file__).with_name('build_android_ci.sh')), 'build', 'apk'],
                env=environment, capture_output=True, text=True,
            )
            return result.returncode, len(counter.read_text().splitlines())

    def test_maven_throttling_retries_then_succeeds(self):
        self.assertEqual(self.run_build('Received status code 429 from server'), (0, 2))

    def test_compile_failure_is_not_retried(self):
        self.assertEqual(self.run_build('Compilation failed: unresolved reference'), (1, 1))


if __name__ == '__main__':
    unittest.main()
