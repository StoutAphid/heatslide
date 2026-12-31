"""Compile and exercise the actual reminder policy with the existing private Android JDK."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
JAVA = ROOT.parent / '.android-tools/jdk/bin'

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(dir=ROOT / 'qa') as scratch:
        subprocess.run([JAVA / 'javac.exe', '-encoding', 'UTF-8', '-d', scratch,
                        ROOT / 'tools/android_demo/ReminderPolicy.java',
                        ROOT / 'tests/ReminderPolicyTest.java'], check=True)
        subprocess.run([JAVA / 'java.exe', '-cp', scratch, 'com.godot.game.ReminderPolicyTest'], check=True)
