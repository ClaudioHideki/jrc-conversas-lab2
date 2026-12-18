"""Static admission for the existing final runtime, never an image build."""
from pathlib import Path
import re
import shlex
import sys

EXPECTED_BASE = 'docker.io/library/ruby:3.4.12-alpine3.24@sha256:a28982cf8ed78eb0d222e51bc6788335d33ef191bfc6fc39da138577e611741d'


def validate(text):
    stages = re.split(r'^FROM ', text, flags=re.MULTILINE)
    if len(stages) < 2:
        raise ValueError('Final runtime stage required')
    final = stages[-1]
    image = final.splitlines()[0].split()[0]
    if image != EXPECTED_BASE:
        raise ValueError('Exact approved pinned Ruby/Alpine runtime required')
    commands = final.replace('\\\n', ' ')
    installs = re.findall(r'^RUN apk update && apk add --no-cache (.+?)(?:&&|$)', commands, re.MULTILINE)
    if not any('ffmpeg' in shlex.split(command, comments=True) for command in installs):
        raise ValueError('ffmpeg must be installed in the final runtime, not just CI or a builder')
    if '--allow-untrusted' in final:
        raise ValueError('APK signature verification must remain enabled')
    return image


if __name__ == '__main__':
    image = validate(Path(sys.argv[1]).read_text(encoding='utf-8'))
    print(image)
