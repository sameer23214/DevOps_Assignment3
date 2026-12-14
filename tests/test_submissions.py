import os
import tempfile
import unittest

from app import storage
from app.server import app


class TestAssignmentSubmission(unittest.TestCase):
    """The three required cases, run against the real API with temporary storage."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.original_file = storage.STORAGE_FILE
        storage.STORAGE_FILE = os.path.join(self.tmp.name, "submissions.json")
        self.client = app.test_client()
        self.valid = {
            "name": "Sameer Ahmad",
            "regNumber": "FA23-BSE-011",
            "title": "DevOps Assignment 3",
            "url": "https://github.com/sameer23214/DevOps_Assignment3",
        }

    def tearDown(self):
        storage.STORAGE_FILE = self.original_file
        self.tmp.cleanup()

    def submit(self, **changes):
        return self.client.post("/api/submissions", json={**self.valid, **changes})

    def test_complete_valid_submission_is_saved(self):
        response = self.submit()
        self.assertEqual(response.status_code, 201)
        self.assertEqual(storage.get_submissions(), [self.valid])

    def test_missing_registration_number_is_rejected(self):
        response = self.submit(regNumber="")
        self.assertEqual(response.status_code, 400)
        self.assertEqual(storage.get_submissions(), [])

    def test_invalid_url_is_rejected_and_not_saved(self):
        response = self.submit(url="not-a-valid-url")
        self.assertEqual(response.status_code, 400)
        self.assertEqual(storage.get_submissions(), [])


if __name__ == "__main__":
    unittest.main()
