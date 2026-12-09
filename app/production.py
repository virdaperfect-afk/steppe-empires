import re

RISK_TERMS = {
    "violence": ["убить", "убийство", "кровь", "оружие", "пытк", "kill", "murder", "blood", "weapon"],
    "fear": ["кошмар", "ужас", "монстр", "страшил", "nightmare", "horror", "terrifying"],
    "dangerous_imitation": ["прыгни с крыши", "повтори дома", "смешай химикаты", "jump off", "mix chemicals"],
}
POSITIVE = ["друж", "помог", "вместе", "узна", "учимся", "доброт", "friend", "help", "together", "learn"]


def review_child_script(title, script):
    title = (title or "").strip()
    script = (script or "").strip()
    if not title:
        raise ValueError("A title is required.")
    if len(script) > 30000:
        raise ValueError("Script exceeds 30000 characters.")
    words = re.findall(r"\b[\w'-]+\b", script, flags=re.UNICODE)
    blocks = [p.strip() for p in re.split(r"\n\s*\n", script) if p.strip()]
    lower = script.lower()
    flags = []
    for category, terms in RISK_TERMS.items():
        matches = [term for term in terms if term in lower]
        if matches:
            flags.append({"category": category, "matched_terms": matches,
                          "message": "Review this passage manually for age-appropriateness and safety."})
    if len(words) < 60:
        flags.append({"category": "length", "matched_terms": [],
                      "message": "Very short script; consider a clear beginning, middle, and ending."})
    if len(words) > 900:
        flags.append({"category": "length", "matched_terms": [],
                      "message": "Long script; consider splitting or shortening it."})
    if not any(term in lower for term in POSITIVE):
        flags.append({"category": "learning_or_prosocial_value", "matched_terms": [],
                      "message": "Consider adding a learning point, helpful action, or positive resolution."})
    return {
        "title": title, "word_count": len(words), "paragraph_count": len(blocks),
        "estimated_narration_minutes": round(len(words) / 130, 1),
        "review_status": "needs_human_review" if flags else "no_automatic_flags",
        "flags": flags,
        "disclaimer": "Automated checks can miss context and cannot certify a video as safe. A person must review the full video.",
    }


def _allocate_scene_durations(counts, duration):
    total_words = sum(counts)
    exact = [duration * count / max(total_words, 1) for count in counts]
    allocated = [max(1, int(value)) for value in exact]
    while sum(allocated) > duration:
        candidates = [i for i, value in enumerate(allocated) if value > 1]
        if not candidates:
            raise ValueError("Target duration is too short for the number of scenes.")
        index = min(candidates, key=lambda i: exact[i] - int(exact[i]))
        allocated[index] -= 1
    remainders = [exact[i] - int(exact[i]) for i in range(len(exact))]
    while sum(allocated) < duration:
        index = max(range(len(allocated)), key=lambda i: (remainders[i], -i))
        allocated[index] += 1
        remainders[index] = -1
    return allocated


def build_scene_plan(title, script, target_duration_seconds=120):
    title = (title or "").strip()
    script = (script or "").strip()
    if not title:
        raise ValueError("A title is required.")
    if not script:
        raise ValueError("Add a script before building a scene plan.")
    if len(script) > 30000:
        raise ValueError("Script exceeds 30000 characters.")
    duration = int(target_duration_seconds)
    if not 30 <= duration <= 900:
        raise ValueError("Target duration must be between 30 and 900 seconds.")
    blocks = [p.strip() for p in re.split(r"\n\s*\n", script) if p.strip()] or [script]
    if len(blocks) > 30:
        raise ValueError("A scene plan can contain no more than 30 scenes; combine some paragraphs.")
    counts = [len(re.findall(r"\b[\w'-]+\b", block, flags=re.UNICODE)) for block in blocks]
    durations = _allocate_scene_durations(counts, duration)
    scenes = []
    for i, (block, seconds) in enumerate(zip(blocks, durations), 1):
        scenes.append({
            "scene": i, "narration": block, "estimated_seconds": seconds,
            "visual_direction": "Create an original, child-friendly visual illustrating this narration.",
            "audio_direction": "Warm, clear narration; gentle music below the voice.",
        })
    return {
        "title": title, "target_duration_seconds": duration, "scene_count": len(scenes),
        "scenes": scenes,
        "production_checklist": [
            "Use original or properly licensed visuals, music, and sound effects.",
            "Check narration pronunciation and captions.",
            "Review every scene for age-appropriate imagery and safe behavior.",
            "Confirm the correct Made for Kids audience setting before upload.",
            "Watch the complete exported video before approval.",
        ],
        "status": "planning_only",
        "note": "Text production plan only; no footage, audio, or finished video is generated.",
    }


def _srt_time(seconds):
    millis = max(0, round(seconds * 1000))
    hours, remainder = divmod(millis, 3600000)
    minutes, remainder = divmod(remainder, 60000)
    secs, millis = divmod(remainder, 1000)
    return f"{hours:02}:{minutes:02}:{secs:02},{millis:03}"


def build_production_package(title, script, target_duration_seconds=120):
    """Build portable text assets for editing: storyboard prompts, SRT captions and checklist."""
    plan = build_scene_plan(title, script, target_duration_seconds)
    elapsed, captions, prompt_rows = 0, [], []
    for scene in plan["scenes"]:
        start, end = elapsed, elapsed + scene["estimated_seconds"]
        captions.append(f"{scene['scene']}\n{_srt_time(start)} --> {_srt_time(end)}\n{scene['narration']}")
        prompt_rows.append({
            "scene": scene["scene"], "duration_seconds": scene["estimated_seconds"],
            "prompt": "Original friendly 3D children's animation, bright readable composition. "
                      + scene["visual_direction"] + " Show this story beat: " + scene["narration"],
            "voiceover_text": scene["narration"], "sound_direction": scene["audio_direction"],
        })
        elapsed = end
    return {
        "title": plan["title"], "status": "ready_for_external_production",
        "storyboards": prompt_rows, "subtitles_srt": "\n\n".join(captions) + "\n",
        "production_checklist": plan["production_checklist"],
        "generation_status": "not_generated",
        "note": "Prompts, narration text and subtitles only. Configure a video/audio generation provider to render media.",
    }
