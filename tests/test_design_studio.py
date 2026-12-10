import pytest

from app.design_studio import build_visual_bible


def test_visual_bible_contains_character_and_environment_sheets():
    result = build_visual_bible(
        "Лесной город", "Город на гигантских деревьях.",
        categories=["characters", "architecture", "landscapes", "nature"],
        detail_level="ultra",
    )
    assert result["status"] == "blueprint_only"
    assert len(result["asset_categories"]) == 4
    assert "character_sheet_prompt" in result["generation_prompts"]
    assert "environment_sheet_prompt" in result["generation_prompts"]
    assert "continuity_rules" in result["world_bible"]


def test_visual_bible_rejects_unknown_style():
    with pytest.raises(ValueError):
        build_visual_bible("Проект", "Описание", style="unknown")


def test_visual_bible_rejects_empty_categories():
    with pytest.raises(ValueError):
        build_visual_bible("Проект", "Описание", categories=[])


def test_visual_bible_rejects_too_long_brief():
    with pytest.raises(ValueError):
        build_visual_bible("Проект", "x" * 12001)
