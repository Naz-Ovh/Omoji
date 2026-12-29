<script lang="ts">
	// Arrow keys are drawn so they do not depend on the visitor's fonts.
	let { label, arrow }: { label?: string; arrow?: 'left' | 'up' | 'down' | 'right' } = $props();

	const turns = { up: 0, right: 90, down: 180, left: 270 };
</script>

<kbd class={{ arrow }}>
	{#if arrow}
		<svg viewBox="0 0 16 16" width="14" height="14" role="img" aria-label="{arrow} arrow">
			<path d="M8 13V3.5M4 7l4-4 4 4" transform="rotate({turns[arrow]} 8 8)" />
		</svg>
	{:else}
		{label}
	{/if}
</kbd>

<style>
	kbd {
		display: inline-grid;
		place-items: center;
		min-width: 40px;
		height: 38px;
		padding: 0 12px 2px;
		border: 1px solid #d4d4d8;
		border-bottom-color: #b9b9c0;
		border-radius: 9px;
		background: linear-gradient(#fff, #f4f4f5);
		box-shadow:
			inset 0 -3px 0 #e4e4e7,
			0 4px 8px -4px rgb(24 24 27 / 0.22);
		font: 550 0.875rem var(--font);
		white-space: nowrap;
	}

	.arrow {
		padding-inline: 0;
	}

	path {
		fill: none;
		stroke: currentColor;
		stroke-width: 1.7;
		stroke-linecap: round;
		stroke-linejoin: round;
	}
</style>
