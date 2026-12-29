<script lang="ts">
	import { heroStyle } from '../emoji/sprite';

	// Each tile sits in a side gutter: `side` picks the gutter, `top` the height within the stage.
	const tiles = [
		{ char: '😂', side: -1, top: '15%', tilt: -10, away: 74 },
		{ char: '❤️', side: -1, top: '68%', tilt: 8, away: 100 },
		{ char: '🚀', side: 1, top: '29%', tilt: 9, away: 96 },
		{ char: '🦊', side: 1, top: '80%', tilt: -8, away: 68 }
	];
	const radii = [210, 300, 400, 510];
</script>

<div class="glow"></div>
<svg class="arcs" width="1040" height="1040" viewBox="-520 -520 1040 1040">
	{#each radii as radius (radius)}
		<circle r={radius} />
	{/each}
</svg>
{#each tiles as tile, order (tile.char)}
	<div class="tile" style="--side:{tile.side};--top:{tile.top};--tilt:{tile.tilt}deg;--away:{tile.away}px;--order:{order}">
		<span class="sprite" style={heroStyle(tile.char)}></span>
	</div>
{/each}

<style>
	.glow {
		position: absolute;
		inset: -12% -16%;
		background: radial-gradient(closest-side, rgb(253 211 77 / 0.3), rgb(253 224 71 / 0.1) 62%, transparent);
	}

	.arcs {
		position: absolute;
		left: 50%;
		top: 50%;
		translate: -50% -50%;
		mask-image: radial-gradient(closest-side, #000 45%, transparent);
	}

	circle {
		fill: none;
		stroke: rgb(24 24 27 / 0.1);
	}

	.tile {
		position: absolute;
		/* Centred `away` px outside the demo column, so it can never cover the field or the picker. */
		left: calc(50% + var(--side) * (var(--column) / 2 + var(--away) * var(--spread, 1)) - 32px);
		top: calc(var(--top) - 32px);
		display: grid;
		place-items: center;
		width: 64px;
		height: 64px;
		border: 1px solid var(--line);
		border-radius: var(--r-m);
		background: var(--white);
		box-shadow: var(--lift);
		rotate: var(--tilt);
		animation: bob 6s ease-in-out calc(var(--order) * -1.4s) infinite alternate;
		animation-play-state: var(--play-state, running);
	}

	.sprite {
		--size: 38px;
	}

	@keyframes bob {
		to {
			translate: 0 -12px;
		}
	}

	@container stage (max-width: 660px) {
		.tile {
			--spread: 0.66;
		}
	}

	@container stage (max-width: 510px) {
		.tile {
			display: none;
		}
	}
</style>
