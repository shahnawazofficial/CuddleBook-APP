import json
import logging
import requests

from app.core.config import settings
from app.services.content_service import quill_plain_text

logger = logging.getLogger(__name__)


class AiService:
    @property
    def provider(self) -> str:
        if settings.openai_api_key:
            return "openai"
        if settings.gemini_api_key:
            return "gemini"
        return "local-preview"

    def _call_llm(self, system_prompt: str, user_content: str) -> str:
        # 1. Try OpenAI if key is present
        if settings.openai_api_key:
            try:
                response = requests.post(
                    "https://api.openai.com/v1/chat/completions",
                    headers={
                        "Authorization": f"Bearer {settings.openai_api_key}",
                        "Content-Type": "application/json"
                    },
                    json={
                        "model": "gpt-4o-mini",
                        "messages": [
                            {"role": "system", "content": system_prompt},
                            {"role": "user", "content": user_content}
                        ],
                        "temperature": 0.3
                    },
                    timeout=15
                )
                if response.status_code == 200:
                    return response.json()["choices"][0]["message"]["content"].strip()
                else:
                    logger.error("OpenAI request failed: %s %s", response.status_code, response.text)
            except Exception as e:
                logger.exception("OpenAI call failed: %s. Falling back...", e)

        # 2. Try Gemini fallback if key is present
        if settings.gemini_api_key:
            try:
                # Using Gemini v1 beta endpoint with API key parameter
                url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key={settings.gemini_api_key}"
                combined_prompt = f"{system_prompt}\n\nInput Content:\n{user_content}"
                response = requests.post(
                    url,
                    headers={"Content-Type": "application/json"},
                    json={
                        "contents": [
                            {
                                "parts": [
                                    {"text": combined_prompt}
                                ]
                            }
                        ],
                        "generationConfig": {
                            "temperature": 0.2
                        }
                    },
                    timeout=15
                )
                if response.status_code == 200:
                    return response.json()["candidates"][0]["content"]["parts"][0]["text"].strip()
                else:
                    logger.error("Gemini request failed: %s %s", response.status_code, response.text)
            except Exception as e:
                logger.exception("Gemini call failed: %s. Falling back to local preview...", e)

        # 3. Fallback to local mock logic if no keys or all requests failed
        return self._local_fallback(system_prompt, user_content)

    def _local_fallback(self, system_prompt: str, user_content: str) -> str:
        # Determine fallback based on prompt cues
        if "grammar" in system_prompt.lower():
            # mock grammar fix
            return " ".join(user_content.strip().split())
        elif "polished" in system_prompt.lower() or "editor" in system_prompt.lower():
            # mock story mode
            cleaned = " ".join(user_content.strip().split())
            if not cleaned:
                return cleaned
            return "[Polished Story Style] " + cleaned[0].upper() + cleaned[1:]
        elif "titles" in system_prompt.lower():
            # mock titles JSON
            words = [word.strip(".,!?;:").title() for word in user_content.split() if len(word.strip(".,!?;:")) > 3]
            anchors = words[:8] or ["Untitled", "Memory"]
            return json.dumps([
                f"The Day of {anchors[0]}",
                f"Remembering {anchors[min(1, len(anchors) - 1)]}",
                f"A Chapter Called {anchors[min(2, len(anchors) - 1)]}",
            ])
        else:
            # mock summary
            cleaned = " ".join(user_content.strip().split())
            sentences = [part.strip() for part in cleaned.replace("!", ".").replace("?", ".").split(".") if part.strip()]
            return ". ".join(sentences[:2]) + ("." if sentences else "")

    def fix_grammar(self, text: str) -> str:
        system_prompt = (
            "You are an AI grammar and spelling correction assistant. "
            "Correct the spelling, grammar, and punctuation of the user's text ONLY. "
            "DO NOT change the tone, word choice, rephrase, or modify the meaning. "
            "If there are no errors, return the input text exactly as is."
        )
        return self._call_llm(system_prompt, text)

    def story_mode(self, text: str) -> str:
        system_prompt = (
            "You are a professional book editor and creative writer. "
            "Rewrite the raw diary notes provided by the user into polished, elegant, narrative prose "
            "in the style of a literary memoir/novel. Preserve all details, emotions, and thoughts "
            "from the original notes, but express them with rich description, smooth flow, and "
            "proper narrative pacing. Do not add outside facts or change the core truth of the entry."
        )
        return self._call_llm(system_prompt, text)

    def title_suggestions(self, content: dict | str) -> list[str]:
        text = quill_plain_text(content)
        system_prompt = (
            "Analyze the following chapter content and suggest 3 to 5 evocative, poetic, and engaging "
            "titles for it. Return ONLY a valid JSON list of strings, like: [\"Title 1\", \"Title 2\", \"Title 3\"]. "
            "Do not include markdown code block formatting, '```json', or any conversational text."
        )
        raw_result = self._call_llm(system_prompt, text)
        try:
            # Clean up any potential markdown formatting
            cleaned = raw_result.strip()
            if cleaned.startswith("```"):
                lines = cleaned.splitlines()
                if lines[0].startswith("```"):
                    lines = lines[1:]
                if lines[-1].startswith("```"):
                    lines = lines[:-1]
                cleaned = "\n".join(lines).strip()
            titles = json.loads(cleaned)
            if isinstance(titles, list):
                return [str(t) for t in titles]
        except Exception:
            logger.warning("Failed to parse LLM title response: %s", raw_result)
        
        # Safe fallback
        words = [word.strip(".,!?;:").title() for word in text.split() if len(word.strip(".,!?;:")) > 3]
        anchors = words[:8] or ["Untitled", "Memory"]
        return [
            f"The Day of {anchors[0]}",
            f"Remembering {anchors[min(1, len(anchors) - 1)]}",
            f"A Chapter Called {anchors[min(2, len(anchors) - 1)]}",
        ]

    def chapter_summary(self, text: str) -> str:
        system_prompt = (
            "Summarize the following chapter content in exactly 2 or 3 sentences. "
            "Focus on the main emotional themes and events. Keep it concise, engaging, "
            "and in third-person or first-person matching the text."
        )
        return self._call_llm(system_prompt, text)
