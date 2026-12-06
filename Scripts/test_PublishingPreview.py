import unittest
from PublishingPreview import validate, history, readme_with_history, START, END

class PublishingPreviewTests(unittest.TestCase):
    def test_newest_first(self):
        first = history("0.4.23", "367", "Initial features")
        second = history("0.4.23", "368", "Fixed grouping", first)
        self.assertIn("### Build 367 — Initial release", second)
        self.assertLess(second.index("### Build 368"), second.index("### Build 367"))
        self.assertIn("Latest build: 368", second)
        for build in ("367", "368"):
            with self.assertRaises(ValueError):
                history("0.4.23", build, "Duplicate", second)

    def test_readme_preservation(self):
        original = "# App\n\nInstructions\n"
        first = history("0.4.23", "367", "Initial")
        readme = readme_with_history(original, "0.4.23", first)
        second = history("0.4.23", "368", "Fixed", first)
        updated = readme_with_history(readme, "0.4.23", second)
        self.assertTrue(updated.startswith(original.rstrip()))
        self.assertEqual(updated.count("### Build 367"), 1)
        self.assertEqual(updated.count(START), 1)
        self.assertEqual(updated.count(END), 1)
        newer = readme_with_history(updated, "0.4.24", history("0.4.24", "369", "Next"))
        self.assertIn("## v0.4.23", newer)

    def test_validation(self):
        validate("0.4.23", "369", "Good")
        for version, build, notes in [("00.4.23","369",""),("0.4.23","107",""),("0.4.23","0369",""),("0.4.23","369","<!-- bad -->")]:
            with self.assertRaises(ValueError):
                validate(version, build, notes)
