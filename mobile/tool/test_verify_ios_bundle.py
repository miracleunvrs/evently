import unittest
from verify_ios_bundle import verify_manifest, verify_engine


class NativeBundleTest(unittest.TestCase):
    def test_legacy_app_is_rejected_before_launch(self):
        with self.assertRaisesRegex(RuntimeError, 'UIScene'):
            verify_manifest({'CFBundleIdentifier': 'kz.evently.eventlyMobile'})

    def test_scene_manifest_is_accepted_for_the_correct_application(self):
        info = {
            'CFBundleIdentifier': 'kz.evently.eventlyMobile',
            'UIApplicationSceneManifest': {'UISceneConfigurations': {
                'UIWindowSceneSessionRoleApplication': [
                    {'UISceneDelegateClassName': 'FlutterSceneDelegate'}]}}
        }
        verify_manifest(info)
        info['CFBundleIdentifier'] = 'another.application'
        with self.assertRaisesRegex(RuntimeError, 'identifier'):
            verify_manifest(info)

    def test_thinned_engine_must_match_the_pinned_sdk(self):
        verify_engine({('NEW', 'arm64')}, {('NEW', 'arm64'), ('INTEL', 'x86_64')})
        with self.assertRaisesRegex(RuntimeError, 'Flutter Engine'):
            verify_engine({('OLD', 'arm64')}, {('NEW', 'arm64')})
        with self.assertRaisesRegex(RuntimeError, 'Flutter Engine'):
            verify_engine(set(), {('NEW', 'arm64')})


if __name__ == '__main__':
    unittest.main()
