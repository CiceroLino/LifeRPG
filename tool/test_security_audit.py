import unittest
from security_audit import build_queries, maven_queries, pub_queries


class DependencyInventoryTest(unittest.TestCase):
    def test_pub_inventory_uses_resolved_versions_and_skips_sdk(self):
        lock = '''packages:
  archive:
    source: hosted
    version: "4.0.9"
  flutter:
    source: sdk
    version: "0.0.0"
sdks:
  dart: ">=3.11.0 <4.0.0"
'''
        self.assertEqual(pub_queries(lock), [{
            'package': {'name': 'archive', 'ecosystem': 'Pub'}, 'version': '4.0.9',
        }])

    def test_unresolved_maven_graph_cannot_pass_scan(self):
        for report in ['+--- org.example:core:1.0 FAILED',
                       '+--- org.example:core:1.0 -> 1.2 FAILED']:
            with self.subTest(report=report), self.assertRaises(ValueError):
                maven_queries(report)

    def test_maven_inventory_uses_the_selected_version(self):
        report = '+--- org.example:core:1.0 -> 1.2\n\\--- org.example:core:1.2 (*)\n'
        self.assertEqual(maven_queries(report), [{
            'package': {'name': 'org.example:core', 'ecosystem': 'Maven'}, 'version': '1.2',
        }])

    def test_build_plugins_use_the_coordinates_known_to_osv(self):
        settings = '''plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}'''
        app = 'dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4") }'
        self.assertEqual(
            [(q['package']['name'], q['version']) for q in build_queries(settings, app)],
            [('com.android.tools.build:gradle', '8.11.1'),
             ('com.android.tools:desugar_jdk_libs', '2.1.4'),
             ('org.jetbrains.kotlin:kotlin-gradle-plugin', '2.4.20')])

    def test_unknown_or_missing_build_plugins_cannot_pass_scan(self):
        known = 'id("com.android.application") version "8.11.1"\n'
        kotlin = 'id("org.jetbrains.kotlin.android") version "2.4.20"\n'
        for settings in ['', known, known + kotlin + 'id("org.example.new") version "1.0"']:
            with self.subTest(settings=settings), self.assertRaises(ValueError):
                build_queries(settings, '')


if __name__ == '__main__':
    unittest.main()
