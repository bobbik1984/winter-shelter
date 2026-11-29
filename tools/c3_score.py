"""Score real C3 blind responses against the key from the exact same capture."""
import argparse
import json
import math
from pathlib import Path


def in_polygon(point, polygon):
    x, y = point
    inside = False
    for index, (x1, y1) in enumerate(polygon):
        x2, y2 = polygon[index - 1]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            inside = not inside
    return inside


def fire_at(uv, key, view):
    width, height = key["viewport"]

    def screen_dist(p, q):
        return math.hypot((p[0] - q[0]) * width, (p[1] - q[1]) * height)

    grid = key["fire"][view]
    samples = sorted(grid["samples"], key=lambda row: screen_dist(uv, row["uv"]))
    best = samples[0]
    distance = screen_dist(uv, best["uv"])
    # Estimate the local size of one projected grid cell to detect out-of-grid
    # or mixed-boundary picks. Never extend a valid patch into the background.
    radius = grid["spacing_m"] * 1.45
    neighbors = [p for p in samples if 0 < math.dist(best["world_xz"], p["world_xz"]) <= radius]
    half_diagonal = max(screen_dist(best["uv"], p["uv"]) for p in neighbors) / 2
    if distance > half_diagonal:
        return {"result": "review", "reason": "落点超出采样覆盖，或指向背景。"}
    if any(p["ok"] != best["ok"] for p in samples[:4]) and distance > half_diagonal * 0.25:
        return {"result": "review", "reason": "处于有效与无效位置之间。"}
    return {"result": "pass" if best["ok"] else "miss", "ignite": best["can_ignite"],
            "placement_reason": best["reason"], "under_roof": best["under_roof"],
            "distance_m": round(best["distance_m"], 2)}


def score(answer, key):
    if answer["fixture"] != key["fixture"]:
        raise ValueError("原图编号不同，不能用这份答案表判分")
    if [r["view"] for r in answer["rounds"]] != ["natural", "furnished"]:
        raise ValueError("缺少按序锁定的两轮回答")
    result = []
    for reply in answer["rounds"]:
        wind = reply["wind"]
        bearing = math.degrees(math.atan2(key["wind_from_screen"][0], -key["wind_from_screen"][1]))
        difference = None if wind == "?" else abs((bearing - int(wind) * 45 + 180) % 360 - 180)
        wind_result = "unknown" if difference is None else (
            "pass" if difference <= 22.5 else "review" if difference <= 27.5 else "miss"
        )
        bed = reply["bed"]
        result.append({"view": reply["view"], "wind": wind_result,
                       "bed": "unknown" if bed is None else (
                           "pass" if in_polygon(bed, key["bedding_polygon_uv"]) else "review"),
                       "fire_in_order": [fire_at(p, key, reply["view"]) for p in reply["fire"]],
                       "unknown_fire": not reply["fire"], "reason_as_given": reply["reason"]})
    return {"participant": answer["participant"], "device": answer["device"],
            "fixture": answer["fixture"], "rounds": result}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("key", type=Path)
    parser.add_argument("responses", nargs="+", type=Path)
    args = parser.parse_args()
    key = json.loads(args.key.read_text(encoding="utf-8"))
    for path in args.responses:
        print(json.dumps(score(json.loads(path.read_text(encoding="utf-8")), key), ensure_ascii=False))


if __name__ == "__main__":
    main()
