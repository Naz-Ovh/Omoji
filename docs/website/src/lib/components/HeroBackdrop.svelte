<script lang="ts">
	import { heroStyle } from '../emoji/sprite';

	// Offsets from the hero's centre line; each desktop position lies on one of the arcs.
	const tiles = [
		{ char: '😂', x: -505, y: 113, tilt: -9, place: 'high left' },
		{ char: '🦊', x: -330, y: 282, tilt: 7, place: 'inner left' },
		{ char: '🎉', x: -625, y: 367, tilt: -13, place: 'low left' },
		{ char: '🚀', x: 515, y: 127, tilt: 8, place: 'high right' },
		{ char: '🍕', x: 340, y: 295, tilt: -8, place: 'inner right' },
		{ char: '❤️', x: 620, y: 347, tilt: 12, place: 'low right' }
	];
	const radii = [270, 400, 520, 640, 780];
</script>

<div class="backdrop" aria-hidden="true">
	<svg width="1600" height="1040" viewBox="-800 -780 1600 1040">
		{#each radii as radius (radius)}
			<circle cx="0" cy="0" r={radius} />
		{/each}
	</svg>
	{#each tiles as tile, order (tile.char)}
		<div class="tile {tile.place}" style="--dx:{tile.x}px;--top:{tile.y}px;--tilt:{tile.tilt}deg;--order:{order}">
			<span class="sprite" style={heroStyle(tile.char)}></span>
		</div>
	{/each}
</div>

<style>
	.backdrop {
		position: absolute;
		inset: 0;
		--spread: 1;
	}

	svg {
		position: absolute;
		left: 50%;
		top: -274px;
		translate: -50% 0;
		mask-image: linear-gradient(to bottom, transparent 6%, #000 42%, #000 68%, transparent 92%);
	}

	circle {
		fill: none;
		stroke: rgb(24 24 27 / 0.075);
	}

	.tile {
		position: absolute;
		left: calc(50% + var(--dx) * var(--spread));
		top: var(--top);
		display: grid;
		place-items: center;
		width: 72px;
		height: 72px;
		margin: -36px 0 0 -36px;
		border-radius: 18px;
		background: var(--white);
		box-shadow:
			0 2px 4px rgb(24 24 27 / 0.04),
			14px 20px 34px -12px rgb(24 24 27 / 0.2);
		rotate: var(--tilt);
		animation: settle 1.2s var(--ease-out) calc(var(--order) * 60ms) both;
	}

	.sprite {
		--size: 42px;
	}

	@keyframes settle {
		from {
			translate: 0 -34px;
			rotate: 0deg;
		}
	}

	@media (max-width: 1340px) {
		.backdrop {
			--spread: 0.86;
		}
	}

	@media (max-width: 1140px) {
		.backdrop {
			--spread: 0.72;
		}

		.inner {
			display: none;
		}

		.low {
			top: 270px;
		}
	}

	@media (max-width: 960px) {
		/* Follows the viewport edge, so the tiles stay clear of the fluid headline. */
		.high.left {
			left: 10.5%;
		}

		.high.right {
			left: 89.5%;
		}

		.low.left {
			left: 7%;
		}

		.low.right {
			left: 93%;
		}
	}

	@media (max-width: 767px) {
		.tile {
			width: 50px;
			height: 50px;
			margin: 0;
			border-radius: 13px;
		}

		.sprite {
			--size: 30px;
		}

		.high {
			top: 16px;
		}

		.high.left {
			left: 12%;
		}

		.high.right {
			left: auto;
			right: 12%;
		}

		.low {
			top: auto;
			bottom: 40px;
		}

		.low.left {
			left: 18px;
		}

		.low.right {
			left: auto;
			right: 18px;
		}
	}
</style>
