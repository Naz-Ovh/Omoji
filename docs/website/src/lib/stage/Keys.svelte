<script lang="ts">
	import type { Chord } from './director.svelte';

	let { chord, pressed, leaving }: { chord: Chord; pressed: boolean; leaving: boolean } = $props();
</script>

<div class={['keys', { leaving }]}>
	<span class="caps">
		{#each chord.caps as cap, i (i)}
			<kbd class={{ pressed }}>
				{#if cap === '→'}
					<svg viewBox="0 0 16 16" width="15" height="15">
						<path d="M3 8h9.5M9 4l4 4-4 4" />
					</svg>
				{:else}
					{cap}
				{/if}
			</kbd>
		{/each}
	</span>
	<span class="label">{chord.label}</span>
</div>

<style>
	.keys {
		display: flex;
		align-items: center;
		justify-content: center;
		gap: 14px;
		height: 48px;
		transition: opacity 0.3s ease;
	}

	.leaving {
		opacity: 0;
	}

	.caps {
		display: flex;
		gap: 8px;
	}

	kbd {
		display: grid;
		place-items: center;
		min-width: 46px;
		height: 44px;
		padding: 0 14px;
		border: 1px solid var(--line);
		border-radius: var(--r-s);
		background: var(--white);
		box-shadow: var(--lift);
		font: 600 0.9375rem var(--font);
		transition:
			transform 0.12s var(--ease-out),
			background-color 0.12s ease,
			border-color 0.12s ease;
	}

	.pressed {
		transform: translateY(3px) scale(0.95);
		border-color: var(--amber-400);
		background: var(--amber-100);
	}

	.label {
		color: var(--muted);
		font-size: 0.9375rem;
		font-weight: 500;
	}

	path {
		fill: none;
		stroke: currentColor;
		stroke-width: 1.8;
		stroke-linecap: round;
		stroke-linejoin: round;
	}
</style>
