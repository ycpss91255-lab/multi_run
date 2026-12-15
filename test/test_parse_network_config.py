#!/usr/bin/env python3
"""Tests for parse_network_config.py"""

import sys
import os
import re
import subprocess
import tempfile

# Add script/ to path so we can import parse_network_config
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "script"))
from parse_network_config import parse  # noqa: E402


def test_single_group():
    config = """
groups:
  robot_a:
    - ros_noetic
    - ros1_bridge
"""
    result = parse(config)
    assert result == {"ros_noetic": ["robot_a"], "ros1_bridge": ["robot_a"]}


def test_multi_group():
    config = """
groups:
  robot_a:
    - ros_noetic
  robot_b:
    - ros2_humble
"""
    result = parse(config)
    assert result == {"ros_noetic": ["robot_a"], "ros2_humble": ["robot_b"]}


def test_ws_in_multiple_groups():
    config = """
groups:
  robot_a:
    - ros_noetic
    - ros1_bridge
  robot_b:
    - ros2_humble
    - ros1_bridge
"""
    result = parse(config)
    assert "robot_a" in result["ros1_bridge"]
    assert "robot_b" in result["ros1_bridge"]
    assert len(result["ros1_bridge"]) == 2


def test_empty_config():
    result = parse("")
    assert result == {}


def assert_invalid_top_level(config, key=None):
    try:
        result = parse(config)
    except ValueError as error:
        assert str(error).strip(), "expected an error message"
        if key is not None:
            assert re.search(rf"\b{re.escape(key)}\b", str(error)), f"expected {key!r} in {error!r}"
    else:
        raise AssertionError(f"expected rejection of {config!r}, got {result!r}")


def test_reject_misspelled_groups_key():
    assert_invalid_top_level("group: {n1: [repo_a]}", "group")


def test_reject_extra_top_level_key():
    assert_invalid_top_level("groups: {n1: [repo_a]}\nfoo: 1", "foo")


def test_reject_top_level_string():
    assert_invalid_top_level("repo_a")


def test_reject_top_level_list():
    assert_invalid_top_level("[repo_a]")


def test_main_rejects_list_without_traceback():
    script = os.path.join(os.path.dirname(__file__), "..", "script", "parse_network_config.py")
    with tempfile.NamedTemporaryFile(mode="w", suffix=".yaml", dir=os.path.dirname(__file__)) as f:
        f.write("[repo_a]")
        f.flush()
        result = subprocess.run([sys.executable, script, f.name], capture_output=True, text=True)

    assert result.returncode != 0
    assert result.stderr.strip()
    assert "Traceback" not in result.stderr, result.stderr


def test_null_groups():
    result = parse("groups:\n")
    assert result == {}


def assert_invalid_groups(config, name):
    try:
        result = parse(config)
    except Exception as error:
        assert name in str(error), f"expected {name!r} in {error!r}"
    else:
        raise AssertionError(f"expected rejection of {name!r}, got {result!r}")


def test_reject_string_members():
    assert_invalid_groups("groups: {n1: repo_a}", "n1")


def test_reject_non_string_member():
    assert_invalid_groups("groups: {n1: [repo_a, 3]}", "n1")


def test_reject_mapping_members():
    assert_invalid_groups("groups: {n1: {a: 1}}", "n1")


def test_reject_non_mapping_groups():
    assert_invalid_groups("groups: [a]", "groups")


def test_main_outputs_lines():
    """main() prints ws_name=net1,net2 lines."""
    from parse_network_config import main
    from io import StringIO

    config = """
groups:
  robot_a:
    - ros_noetic
  robot_b:
    - ros2_humble
    - ros_noetic
"""
    with tempfile.NamedTemporaryFile(mode="w", suffix=".yaml", delete=False) as f:
        f.write(config)
        f.flush()
        tmp_path = f.name

    old_argv = sys.argv
    old_stdout = sys.stdout
    sys.argv = ["parse_network_config.py", tmp_path]
    sys.stdout = StringIO()
    try:
        main()
    except SystemExit:
        pass
    output = sys.stdout.getvalue()
    sys.argv = old_argv
    sys.stdout = old_stdout
    os.unlink(tmp_path)

    lines = output.strip().splitlines()
    line_map = dict(line.split("=", 1) for line in lines)
    assert "robot_a" in line_map["ros_noetic"]
    assert "robot_b" in line_map["ros_noetic"]
    assert line_map["ros2_humble"] == "robot_b"


if __name__ == "__main__":
    tests = [f for f in dir() if f.startswith("test_")]
    passed = 0
    failed = 0
    for test_name in sorted(tests):
        try:
            globals()[test_name]()
            print(f"  PASS  {test_name}")
            passed += 1
        except AssertionError as e:
            print(f"  FAIL  {test_name}: {e}")
            failed += 1
        except Exception as e:
            print(f"  ERROR {test_name}: {e}")
            failed += 1

    print(f"\n{passed + failed} tests, {passed} passed, {failed} failed")
    sys.exit(1 if failed else 0)
