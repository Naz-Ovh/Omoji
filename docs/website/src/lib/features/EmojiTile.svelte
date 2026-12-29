<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import { idOf } from '../emoji/sprite';

	const rows = [
		'🚀 🦊 🍕 💜 🎸 🐙 🌈 🥑 🎯 🐧 🍩 💎 🦋 🍓',
		'🎧 🌵 😎 🏆 🐳 🍣 ⚡ 🦄 🎨 ☕ 🐢 🔥 🍀 👑',
		'🐼 🍉 🎉 💻 🌸 🤖 🏀 🍋 🐝 🎁 🌍 🥐 👻 🎮'
	].map((row) => row.split(' ').map(idOf));
</script>

<article>
	<div class="wall" aria-hidden="true">
		{#each rows as row, r (r)}
			<!-- The row is drawn twice, so sliding by half its width loops without a seam. -->
			<div class={['row', { back: r % 2 === 1 }]} style="--time:{64 + r * 14}s">
				{#each [...row, ...row] as id, i (i)}
					<span class="tile"><Emoji {id} size={31} /></span>
				{/each}
			</div>
		{/each}
	</div>
	<h2>All 3,781 of them.</h2>
	<p>Every Unicode 16.0 emoji. Search by name, or by what it makes you think of.</p>
</article>

<style>
	article {
		display: flex;
		flex-direction: column;
		overflow: hidden;
		background: var(--amber-400);
	}

	.wall {
		display: grid;
		gap: 10px;
		margin: -4px calc(var(--pad) * -1) auto;
		padding-bottom: 26px;
	}

	.row {
		display: flex;
		width: max-content;
		animation: slide var(--time) linear infinite;
	}

	.back {
		animation-direction: reverse;
	}

	/* The spacing is a margin, not a gap, so half the row is exactly one copy. */
	.tile {
		display: grid;
		place-items: center;
		width: 54px;
		height: 54px;
		margin-right: 10px;
		border-radius: var(--r-m);
		background: rgb(255 255 255 / 0.92);
	}

	@keyframes slide {
		to {
			transform: translateX(-50%);
		}
	}

	article:hover .row {
		animation-play-state: paused;
	}

	p {
		max-width: 26rem;
		margin-top: 6px;
		color: #3f2d06;
	}
</style>
