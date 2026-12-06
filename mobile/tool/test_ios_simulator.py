import tempfile
import unittest
from pathlib import Path
from ios_simulator import find_simulator_app


class SimulatorApplicationResolutionTest(unittest.TestCase):
    def test_legacy_simulator_and_custom_xcode_path(self):
        with tempfile.TemporaryDirectory() as root:
            xcode = Path(root) / 'Xcode With Spaces.app'
            app = xcode / 'Contents/Developer/Applications/Simulator.app'
            app.mkdir(parents=True)
            self.assertEqual(find_simulator_app(xcode), app)
            self.assertEqual(find_simulator_app(xcode / 'Contents/Developer'), app)

    def test_xcode_27_devicehub_without_simulator_app(self):
        with tempfile.TemporaryDirectory() as root:
            developer = Path(root) / 'Xcode.app/Contents/Developer'
            app = developer.parent / 'Applications/DeviceHub.app'
            app.mkdir(parents=True)
            self.assertEqual(find_simulator_app(developer), app)

    def test_missing_components_have_an_actionable_error(self):
        with tempfile.TemporaryDirectory() as root:
            with self.assertRaisesRegex(RuntimeError, 'complete its component installation'):
                find_simulator_app(Path(root) / 'Developer')


if __name__ == '__main__':
    unittest.main()
