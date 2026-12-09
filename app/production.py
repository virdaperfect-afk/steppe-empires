import re

RISK_TERMS = {
 "violence": ["убить","убийство","кровь","оружие","пытк","kill","murder","blood","weapon"],
 "fear": ["кошмар","ужас","монстр","страшил","nightmare","horror","terrifying"],
 "dangerous_imitation": ["прыгни с крыши","повтори дома","смешай химикаты","jump off","mix chemicals"],
}
POSITIVE = ["друж","помог","вместе","узна","учимся","доброт","friend","help","together","learn"]

def review_child_script(title, script):
 title=(title or "").strip(); script=(script or "").strip()
 if not title: raise ValueError("A title is required.")
 if len(script)>30000: raise ValueError("Script exceeds 30000 characters.")
 words=re.findall(r"\b[\w'-]+\b",script,flags=re.UNICODE)
 blocks=[p.strip() for p in re.split(r"\n\s*\n",script) if p.strip()]
 lower=script.lower(); flags=[]
 for category,terms in RISK_TERMS.items():
  matches=[term for term in terms if term in lower]
  if matches: flags.append({"category":category,"matched_terms":matches,"message":"Review this passage manually for age-appropriateness and safety."})
 if len(words)<60: flags.append({"category":"length","matched_terms":[],"message":"Very short script; consider a clear beginning, middle, and ending."})
 if len(words)>900: flags.append({"category":"length","matched_terms":[],"message":"Long script; consider splitting or shortening it."})
 if not any(term in lower for term in POSITIVE): flags.append({"category":"learning_or_prosocial_value","matched_terms":[],"message":"Consider adding a learning point, helpful action, or positive resolution."})
 return {"title":title,"word_count":len(words),"paragraph_count":len(blocks),"estimated_narration_minutes":round(len(words)/130,1),"review_status":"needs_human_review" if flags else "no_automatic_flags","flags":flags,"disclaimer":"Automated checks can miss context and cannot certify a video as safe. A person must review the full video."}

def build_scene_plan(title,script,target_duration_seconds=120):
 title=(title or "").strip(); script=(script or "").strip()
 if not title: raise ValueError("A title is required.")
 if not script: raise ValueError("Add a script before building a scene plan.")
 if len(script)>30000: raise ValueError("Script exceeds 30000 characters.")
 duration=int(target_duration_seconds)
 if not 30<=duration<=900: raise ValueError("Target duration must be between 30 and 900 seconds.")
 blocks=[p.strip() for p in re.split(r"\n\s*\n",script) if p.strip()] or [script]
 counts=[len(re.findall(r"\b[\w'-]+\b",b,flags=re.UNICODE)) for b in blocks]
 total=sum(counts); scenes=[]; elapsed=0
 for i,(block,count) in enumerate(zip(blocks,counts),1):
  seconds=max(3,round(duration*count/max(total,1)))
  scenes.append({"scene":i,"narration":block,"estimated_seconds":seconds,"visual_direction":"Create an original, child-friendly visual illustrating this narration.","audio_direction":"Warm, clear narration; gentle music below the voice."})
  elapsed+=seconds
 scenes[-1]["estimated_seconds"]+=duration-elapsed
 return {"title":title,"target_duration_seconds":duration,"scene_count":len(scenes),"scenes":scenes,"production_checklist":["Use original or properly licensed visuals, music, and sound effects.","Check narration pronunciation and captions.","Review every scene for age-appropriate imagery and safe behavior.","Confirm the correct Made for Kids audience setting before upload.","Watch the complete exported video before approval."],"status":"planning_only","note":"Text production plan only; no footage, audio, or finished video is generated."}
