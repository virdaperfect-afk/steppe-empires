# Virda Film Studio — provider and production architecture

This repository is **Virda YouTube Manager**. This feature extends that product; it does not introduce or refer to a separate Virda V6 application.

## Production pipeline

1. Brief interpreter: turn the user's description into genre, audience, duration, aspect ratio, language, visual style and constraints.
2. Script room: synopsis, screenplay, dialogue, scene breakdown and continuity bible.
3. Storyboard: one visual prompt per shot, camera/lens/motion, duration and reference-image links.
4. Asset generation: character/location reference images, then short video shots. Keep a project-level character bible and reuse approved reference assets.
5. Audio: narration, dialogue, ambience, music and sound effects as separate tracks.
6. Assembly: FFmpeg timeline, transitions, titles, subtitles, loudness normalization and final MP4.
7. Quality gate: verify missing shots, duration, aspect ratio, audio clipping, subtitle timing and human approval before YouTube upload.

## Provider strategy

Provider access is capability-specific; there is no universal provider that can generate every asset. The initial candidate order is:

| Capability | Candidate | Access reality |
|---|---|---|
| Local image/video | ComfyUI + installed open models | No per-generation API fee, but needs a capable GPU and power |
| Text/storyboard | Gemini API | Free quota may be available; quotas and model access change |
| Text/script | Groq API | Free developer tier may be available; limits apply |
| Image/text | Hugging Face Inference | Free credits/availability are limited and model-dependent |
| Image/video/TTS | fal.ai | Trial/paid credits; do not assume free |

A provider is eligible only when its adapter is implemented, credentials or local endpoint are configured, and the requested capability is supported. A 429/quota failure triggers cooldown and fallback; authentication, invalid prompt, safety refusal and malformed-output errors must not be blindly retried on another provider. Never create or rotate keys automatically, bypass quotas, or silently incur charges.

## Autonomous operation and persistence

The router primitive in `app/provider_router.py` provides capability matching, ordered fallback and process-local cooldown. It is not yet a complete production integration. Before enabling unattended long-form production, wire provider-specific adapters, persist jobs/attempts/cooldowns in PostgreSQL, run a durable background worker, store media in R2/S3, add cancellation and per-project budgets, and expose progress/retry controls in the dashboard. Render Free services can sleep and are not suitable as a guaranteed always-on video worker.

## Required safety and cost controls

- Default to free/local providers; paid providers remain opt-in per project.
- Show estimated/known cost and provider before submission.
- Enforce per-project spend ceilings and maximum retries.
- Never treat free-tier quotas as unlimited or rotate accounts to evade limits.
- Store secrets only in deployment environment variables; never commit API keys.
- Keep generated YouTube uploads private until the user approves them.
- Use licensed or original music/voice assets and preserve source/license metadata.

## Configuration to add when adapters are wired

- `COMFYUI_URL` (optional self-hosted ComfyUI endpoint)
- `GEMINI_API_KEY`
- `GROQ_API_KEY`
- `HF_TOKEN`
- Existing `FAL_API_KEY` and explicit paid-generation enable switch

No API key is created by this change. Free-tier limits vary by account, region, model and date.
