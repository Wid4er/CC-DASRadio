import base64
import io
import json
from pathlib import Path
import tarfile
from tempfile import TemporaryDirectory
import unittest

from deploy import SERVICES, read_images, release_bundle


class ImageReleaseTests(unittest.TestCase):
    revision = "a" * 40
    repository = "Wid4er/CC-DASRadio"

    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.images = {}
        for service in SERVICES:
            image = f"ghcr.io/{self.repository.lower()}/{service}@sha256:{'b' * 64}"
            self.images[service] = image
            self.write_digest(service, self.revision, image)

    def write_digest(self, service, revision, image):
        (self.directory / f"{service}.digest").write_text(f"{revision}\n{image}\n")

    def test_reads_all_images_from_the_same_ci_commit(self):
        self.assertEqual(read_images(self.directory, self.repository, self.revision), self.images)

    def test_rejects_another_commit_or_a_mutable_or_foreign_image(self):
        service = "radio-service"
        for revision, image in (
            ("c" * 40, self.images[service]),
            (self.revision, f"ghcr.io/wid4er/cc-dasradio/{service}:latest"),
            (self.revision, self.images[service].replace("/wid4er/", "/another-owner/")),
        ):
            with self.subTest(revision=revision, image=image):
                self.write_digest(service, revision, image)
                with self.assertRaises(ValueError):
                    read_images(self.directory, self.repository, self.revision)

    def test_bundles_only_compose_configuration_and_pinned_images(self):
        archive = io.BytesIO(base64.b64decode(release_bundle(self.images)))
        with tarfile.open(fileobj=archive, mode="r:gz") as release:
            self.assertEqual(
                set(release.getnames()),
                {"compose.yaml", "infra/compose.azure.yaml", "infra/Caddyfile", "images.json"},
            )
            with release.extractfile("images.json") as config:
                services = json.load(config)["services"]
            self.assertEqual(services["postgres"], {"restart": "unless-stopped"})
            for service, image in self.images.items():
                self.assertEqual(services[service]["image"], image)
