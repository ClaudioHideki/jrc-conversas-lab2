import unittest
from pathlib import Path
from jrc_call_center_audio_runtime_check import validate, EXPECTED_BASE


class AudioRuntimeCheckTest(unittest.TestCase):
    def source(self):
        return (Path(__file__).resolve().parents[1] / 'docker/Dockerfile').read_text(encoding='utf-8')

    def test_exact_current_final_runtime_declares_decoder(self):
        self.assertEqual(validate(self.source()), EXPECTED_BASE)

    def test_builder_only_install_does_not_supply_the_final_runtime(self):
        source = self.source().replace('  ffmpeg ', '  another-package ')
        source = 'FROM ignored AS builder\nRUN apk update && apk add --no-cache ffmpeg\n' + source
        with self.assertRaises(ValueError):
            validate(source)

    def test_missing_runtime_package_fails(self):
        with self.assertRaises(ValueError):
            validate(self.source().replace('  ffmpeg ', '  another-package '))

    def test_comment_is_not_an_install(self):
        with self.assertRaises(ValueError):
            validate(self.source().replace('  ffmpeg ', '  # ffmpeg '))

    def test_changed_or_unpinned_base_is_not_silently_accepted(self):
        for image in ['ruby:3.4-alpine', 'untrusted.invalid/' + EXPECTED_BASE]:
            with self.subTest(image=image), self.assertRaises(ValueError):
                validate(self.source().replace(EXPECTED_BASE, image))

    def test_untrusted_apk_is_refused(self):
        with self.assertRaises(ValueError):
            validate(self.source() + '\nRUN apk add --allow-untrusted ffmpeg\n')


    def workflow_probe(self):
        text = (Path(__file__).resolve().parents[1] / '.github/workflows/call-center-administration.yml').read_text(encoding='utf-8')
        return text.split('      - name: Actual pinned Alpine audio dependency without a product image build\n', 1)[1].split('      - uses: ruby/setup-ruby@v1', 1)[0]

    def test_dependency_probe_cannot_build_publish_or_bypass_signatures(self):
        text = self.workflow_probe()
        for forbidden in ['docker build', 'docker push', '--privileged', 'docker.sock', '--allow-untrusted']:
            with self.subTest(forbidden=forbidden):
                self.assertNotIn(forbidden, text)
        for required in ['docker run --rm --pull=always --platform linux/amd64', '--repositories-file',
                         'https://dl-cdn.alpinelinux.org/alpine/v3.24/main', 'https://dl-cdn.alpinelinux.org/alpine/v3.24/community']:
            self.assertIn(required, text)

    def test_probe_is_bounded_and_never_writes_the_checkout(self):
        text = self.workflow_probe()
        for required in ['timeout-minutes: 8', '--memory=1g --memory-swap=1g --cpus=1 --pids-limit=64',
                         'dst=/source/app/services/jrc_contact_center,readonly', 'timeout 240 apk add', '--env GITHUB_SHA', "proof['source_sha'] == os.environ['GITHUB_SHA']"]:
            self.assertIn(required, text)


if __name__ == '__main__':
    unittest.main()
