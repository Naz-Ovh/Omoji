// The demo's emoji. Only the characters are chosen by hand; names, keywords and groups come from data/unicode.
export const SELECTION = `
😀 😃 😄 😁 😆 😅 🤣 😂 🙂 😉 😊 🥰 😍 🤩 😘 😛 🤪 🤗 🤫 🤔 🫡 😐 😴 🤯 🥳 😎 🤓 😕 🥺 😢 😭 😱 😤 😡 💀 🤖 👻 ❤️ 🧡 💛 💚 💙 💜 💔 ✨ 💯 💥
👋 ✋ 👌 ✌️ 🤞 🤟 🤙 👈 👉 👆 👇 👍 👎 ✊ 👏 🙌 🤝 🙏 💪 👀 🧠 🧑‍💻 🧑‍🚀 🧙 🏃
🐶 🐱 🐰 🦊 🐻 🐼 🐯 🦁 🐮 🐷 🐵 🐧 🦅 🐴 🦄 🐝 🦋 🐢 🐙 🐬 🐳 🌵 🌴 🌱 🍀 🌸
🍎 🍊 🍋 🍌 🍉 🍇 🍓 🍒 🍍 🥑 🥕 🥐 🧀 🍔 🍟 🍕 🌮 🍣 🍩 🍪 🎂 🍫 ☕ 🍺 🥂
🌍 🏖️ 🏝️ 🏠 🏰 🌅 🚗 🚲 🚆 ✈️ 🚀 ⛵ 🕒 ⏰ 🌙 ☀️ ⭐ 🌈 ☁️ ❄️ 🔥 💧 🌊
🎃 🎄 🪅 🪩 🪇 👒 👯 🍹 😜 🍰 🎈 🎉 🎊 🎁 🏆 🥇 ⚽ 🏀 🎾 🎯 🎮 🎲 🎨 🎭
👟 👑 💎 🔔 🎵 🎶 🎤 🎧 🎸 📱 💻 💡 📚 📝 ✏️ 📌 🔒 🔑 🔨 ⚙️ 📅 📈 🛒
✅ ❌ ❓ ❗ ⚠️ 🚫 ♻️ ⚡ 🔴 🟢 🔵 ▶️ 🔁
🏁 🚩 🏴 🏳️ 🏳️‍🌈 🇪🇺 🇯🇵 🇧🇷 🇩🇪 🇫🇷 🇮🇳
`
	.trim()
	.split(/\s+/);

/** The only emoji whose skin tones the demo opens; the others are stored without variants. */
export const TONED = ['👍'];

/** Emoji on the large tiles floating beside the demo. */
export const HERO = ['😂', '🚀', '❤️', '🦊'];
