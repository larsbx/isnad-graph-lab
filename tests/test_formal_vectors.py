"""The Lean conformance vectors are current: regenerated from the committed graph,
they match ``formal/vectors/conformance.json`` byte for byte."""

import importlib.util
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
VECTORS = ROOT / "formal" / "vectors" / "conformance.json"


def _exporter():
    spec = importlib.util.spec_from_file_location("export_vectors",
                                                  ROOT / "tools" / "export_vectors.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


@pytest.fixture(scope="module")
def committed():
    if not (ROOT / "data" / "graph" / "manifest.json").exists():
        pytest.skip("no committed graph")
    from isnad_graph.graph import IsnadGraph

    return _exporter(), IsnadGraph.load(ROOT / "data" / "graph")


def test_vectors_are_current(committed):
    exporter, g = committed
    assert exporter.render(exporter.vectors(g)) == VECTORS.read_text(encoding="utf-8"), (
        "formal/vectors/conformance.json is stale: run python tools/export_vectors.py")


def test_vectors_cover_every_verdict():
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    assert {row[2] for row in data["chronology"]} == {
        "unknown", "conflict", "impossible", "implausible", "consistent"}
    assert {(row[0], row[1]) for row in data["verdict"]} >= {
        (r, g) for r in [None, *range(1, 13)] for g in (False, True)}


def test_vectors_cover_every_phase_and_both_common_link_outcomes():
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    assert {p[0] for row in data["phases"] for p in row[4]} == {
        "quiet", "hearing", "teaching", "both"}
    assert {(row[2] is None, row[3] is None) for row in data["phases"]} == {
        (False, False), (False, True), (True, False), (True, True)}
    assert {row[3] is None for row in data["common_link"]} == {True, False}
    assert max(len(row[2]) for row in data["common_link"]) >= 4  # strands of several links


def test_inference_vectors_cover_every_abstention_and_ordered_successes():
    rows = json.loads(VECTORS.read_text(encoding="utf-8"))["inference"]
    assert {row[4] for row in rows} == {
        None, "no_matn_boundary", "tahwil", "no_isnad_mentions", "unresolved_mention"}
    tied = [row for row in rows if row[5] and len(row[5]) > 1
            and len({m[1] for m in row[0] if m[2] <= row[1]})
            < sum(m[2] <= row[1] for m in row[0])]
    assert len(tied) >= 20  # ties in position check that both sides sort stably


def test_stratified_vectors_cover_the_published_comparisons_and_edge_cases():
    rows = json.loads(VECTORS.read_text(encoding="utf-8"))["stratified"]
    assert {row[2] for row in rows} == {"finite", "infinite", "undefined"}
    assert any(row[4] is None for row in rows) and min(r[4] for r in rows if r[4]) < 1e-60
    assert any(len(row[0]) == 3 for row in rows)  # three strata pool
    assert any(n1 == 0 or n0 == 0 for row in rows for _, n1, _, n0 in row[0])


def test_assess_vectors_cover_every_flag_verdict_and_report_outcome():
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    chains, reports = data["assess"], data["report"]
    assert {row[5] for row in chains} == set(range(6))  # every verdict
    assert {bit for row in chains for bit in (1, 2, 4, 8) if row[6] & bit} == {1, 2, 4, 8}
    assert any(not row[1] for row in chains)  # a chain without links
    assert any(n[0] is None and not n[1] for row in chains for lk in row[1] for n in lk[:2])
    assert {row[2] != 0 for row in reports} == {True, False}
    assert any(all(v > 1 for v, _ in row[0]) for row in reports)  # no acceptable route
    assert any(len(row[0]) > 1 and row[2] != 0 for row in reports)  # shared across routes


def test_normalize_vectors_cover_repeats_gaps_and_both_kinds_of_report():
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    rows, shapes = data["normalize"], data["shape"]
    assert {row[1] for row in rows} == {True, False}
    assert {f for row in rows for kind, f in row[0] if kind == "m"} == {1, 2, 4, 8}
    assert any(row[6] > 0 for row in rows) and any(row[4] and row[5] for row in rows)
    assert any(a == b for row in rows for a, b in zip(row[2], row[2][1:], strict=False))
    assert any(row[0] and row[0][0] == -1 for row in shapes)
    assert any(a == b for row in shapes for a, b in zip(row[0], row[0][1:], strict=False))


def test_lifespan_vectors_cover_every_basis_and_both_conflicts():
    rows = json.loads(VECTORS.read_text(encoding="utf-8"))["lifespan"]
    assert {row[1][4] for row in rows} == {"recorded", "age", "prior", "none"}
    assert {row[1][5] for row in rows} == {"recorded", "tabaqa", "none"}
    conflicts = [row for row in rows if row[1][6]]
    assert any(e[1][0] > e[0][1] for e, _ in conflicts)  # born after the recorded death
    assert any(e[2] is not None and e[1][0] <= e[0][1] for e, _ in conflicts)  # age mismatch


def test_sigha_vectors_cover_every_reading():
    data = json.loads(VECTORS.read_text(encoding="utf-8"))
    gaps, links = data["gap"], data["links"]
    assert all(any(row[1][k] for row in gaps) for k in (2, 3))  # tahwil, conjunction
    assert any(row[1][1] is not None for row in gaps) and any(row[1][4] for row in gaps)
    assert len({row[1][0] for row in gaps}) >= 12  # nearly every mode read
    assert any(row[5] > 0 for row in links) and any(row[5] == 0 and row[2] for row in links)
    assert any(-1 in row[0] for row in links) and data["lexicon"]["proclitic"]
