#!/usr/bin/env python3
"""Parse .multi_network.yaml into ws_name=network1,network2 lines for bash.

Usage:
    python3 parse_network_config.py .multi_network.yaml

Output format (one line per workspace):
    ros_noetic=robot_a
    ros1_bridge=robot_a,robot_b
"""

import sys
import yaml


def parse(config_text):
    """Parse network config text, return {ws_name: [group_names]} dict."""
    data = yaml.safe_load(config_text)
    if data is None and yaml.compose(config_text) is None:
        return {}
    if not isinstance(data, dict):
        raise ValueError("Network config must be a mapping")
    for key in data:
        if key != "groups":
            raise ValueError(f"Unknown top-level key: {key!r}")

    groups = data.get("groups")
    if groups is None:
        return {}
    if not isinstance(groups, dict):
        raise ValueError("groups must be a mapping")

    ws_map = {}
    for group_name, members in groups.items():
        if not isinstance(members, list) or not all(isinstance(ws, str) for ws in members):
            raise ValueError(f"Group {group_name!r} must be a list of strings")
        for ws in members:
            ws_map.setdefault(ws, []).append(group_name)
    return ws_map


def main():
    if len(sys.argv) < 2:
        print("Usage: parse_network_config.py <config.yaml>", file=sys.stderr)
        sys.exit(1)

    try:
        with open(sys.argv[1]) as f:
            ws_map = parse(f.read())
    except (OSError, ValueError, yaml.YAMLError) as error:
        sys.exit(str(error))

    for ws, nets in sorted(ws_map.items()):
        print(f"{ws}={','.join(nets)}")


if __name__ == "__main__":
    main()
