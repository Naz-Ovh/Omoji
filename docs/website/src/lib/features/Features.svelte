<script lang="ts">
	import EmojiTile from './EmojiTile.svelte';
	import KeyboardTile from './KeyboardTile.svelte';
	import LaunchTile from './LaunchTile.svelte';
	import SetupTile from './SetupTile.svelte';
</script>

<section class="wrap" aria-label="Features">
	<LaunchTile />
	<KeyboardTile />
	<EmojiTile />
	<SetupTile />
</section>

<style>
	section {
		--pad: clamp(22px, 2.4vw, 34px);
		position: relative;
		display: grid;
		grid-template-columns: repeat(12, minmax(0, 1fr));
		gap: 16px;
		padding-bottom: 40px;
	}

	section :global(> article) {
		grid-column: span 7;
		min-width: 0;
		padding: var(--pad);
		border-radius: 24px;
	}

	section :global(> article:nth-child(1)) {
		grid-column: span 4;
	}

	section :global(> article:nth-child(2)) {
		grid-column: span 8;
	}

	section :global(> article:nth-child(3)) {
		grid-column: span 5;
	}

	section :global(h2) {
		margin: 0;
		font-size: clamp(1.5rem, 2.1vw, 1.875rem);
		font-weight: 600;
		line-height: 1.15;
		letter-spacing: -0.03em;
		text-wrap: balance;
	}

	@media (max-width: 1039px) {
		section :global(> article:nth-child(n)) {
			grid-column: 1 / -1;
		}
	}
</style>
