import unittest
from unittest.mock import Mock, patch
import ensure_docker


class DockerStartupTest(unittest.TestCase):
    def test_running_daemon_does_not_open_desktop(self):
        start = Mock()
        ensure_docker.ensure_ready(ready=lambda: True, start=start)
        start.assert_not_called()

    def test_stopped_daemon_is_started_once_and_waited_for(self):
        ready = Mock(side_effect=[False, False, True])
        start, pause = Mock(), Mock()
        ensure_docker.ensure_ready(ready=ready, start=start,
            pause=pause, now=Mock(side_effect=[0, 1, 2]))
        start.assert_called_once_with()
        pause.assert_called_once_with(2)
        self.assertEqual(ready.call_count, 3)

    def test_wait_has_a_deadline_and_an_actionable_error(self):
        with self.assertRaisesRegex(RuntimeError, '120 секунд'):
            ensure_docker.ensure_ready(ready=lambda: False, start=Mock(),
                now=Mock(side_effect=[0, 121]), pause=Mock())

    def test_docker_info_timeout_is_not_readiness(self):
        with patch.object(ensure_docker.subprocess, 'run',
                side_effect=ensure_docker.subprocess.TimeoutExpired('docker', 5)):
            self.assertFalse(ensure_docker.daemon_ready())

    def test_explicit_remote_daemon_does_not_launch_local_desktop(self):
        with patch.dict(ensure_docker.os.environ, {'DOCKER_HOST': 'tcp://remote:2376'}):
            with patch.object(ensure_docker.subprocess, 'run') as run:
                with self.assertRaisesRegex(RuntimeError, 'DOCKER_HOST'):
                    ensure_docker.start_desktop()
                run.assert_not_called()


if __name__ == '__main__':
    unittest.main()
