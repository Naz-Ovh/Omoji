// The demo's emoji. Only the characters are chosen by hand; names, keywords and groups come from data/unicode.
export const SELECTION = `
😀 😃 😄 😁 😆 😅 🤣 😂 🙂 😉 😊 🥰 😍 🤩 😘 😛 🤪 🤗 🤫 🤔 🫡 😐 😴 🤯 🥳 😎 🤓 😕 🥺 😢 😭 😱 😤 😡 💀 🤖 👻 ❤️ 🧡 💛 💚 💙 💜 💔 ✨ 💯 💥
👋 🤚 🖐️ ✋ 🖖 🫱 🫲 🫳 🫴 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ 👍 👎 ✊ 👏 🙌 🫶 👐 🤲 🤝 🙏 💪 👀 🧠 🧑‍💻 🧑‍🚀 🧙 🏃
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

/** The emoji stored with their skin tones: everything the demo's tone scene shows. The others keep the default tone. */
export const TONED =
	'👋 🤚 🖐️ ✋ 🖖 🫱 🫲 🫳 🫴 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ 👍 👎 ✊ 👏 🙌 🫶 👐 🤲 🤝 🙏'.split(' ');

/** Emoji on the large tiles floating beside the demo. */
export const HERO = ['😂', '🚀', '❤️', '🦊'];
