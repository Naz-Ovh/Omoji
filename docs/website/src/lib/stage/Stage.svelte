<script lang="ts">
	import { onMount } from 'svelte';
	import Picker from '../demo/Picker.svelte';
	import Backdrop from './Backdrop.svelte';
	import Composer from './Composer.svelte';
	import Keys from './Keys.svelte';
	import { Director } from './director.svelte';

	const director = new Director();

	let playing = $state(true);
	let hidden = $state(false);
	/** Set once the browser allows motion; without it there is nothing to pause. */
	let animated = $state(false);

	onMount(() => {
		const reduced = matchMedia('(prefers-reduced-motion: reduce)');
		const follow = () => (animated = !reduced.matches);
		follow();
		hidden = document.hidden;
		reduced.addEventListener('change', follow);
		return () => {
			reduced.removeEventListener('change', follow);
			director.pause();
		};
	});

	$effect(() => {
		if (animated && playing && !hidden) director.play();
		else director.pause();
	});
</script>

<svelte:document onvisibilitychange={() => (hidden = document.hidden)} />

<div class={['stage', { paused: !playing }]}>
	<p class="visually-hidden">
		Animated demonstration: Super+E opens the omoji picker over a message field, typing filters the emoji, and Enter
		inserts the selection. Ctrl+Enter collects several emoji, and Shift+Enter changes the skin tone of all of them.
	</p>

	<div class="scenery" aria-hidden="true" inert>
		<Backdrop />
		<div class="rig">
			<div class={['message', { resting: !director.raised }]}>
				<Composer message={director.message} inserted={director.inserted} leaving={director.leaving} />
			</div>
			<div class={['popup', { open: director.picker.open }]}>
				<Picker picker={director.picker} />
			</div>
			<Keys chord={director.chord} pressed={director.pressed} leaving={director.leaving} />
		</div>
	</div>

	{#if animated}
		<button type="button" onclick={() => (playing = !playing)} aria-label={playing ? 'Pause demo' : 'Play demo'}>
			<svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true">
				<path d={playing ? 'M4 3h3v10H4zM9 3h3v10H9z' : 'M5 3l8 5-8 5z'} />
			</svg>
		</button>
	{/if}
</div>

<style>
	.stage {
		position: relative;
		container: stage / inline-size;
	}

	.paused {
		--play-state: paused;
	}

	/* The popup keeps the app's own pixel sizes, and --zoom fits it beside the headline. */
	.scenery {
		--zoom: calc(0.82 * var(--rig, 1));
		--columns: 9;
		--popup: calc(var(--columns) * 48px + 98px);
		--column: calc(var(--popup) * var(--zoom));
		position: relative;
		display: grid;
		justify-items: center;
		user-select: none;
	}

	.rig {
		position: relative;
		display: grid;
		gap: 12px;
		width: var(--popup);
		zoom: var(--zoom);
	}

	/* With the picker closed the field rests mid-stage, and makes room just before the shortcut goes down. */
	.message {
		position: relative;
		z-index: 1;
		transition: transform 0.42s var(--ease-out);
	}

	.message.resting {
		transform: translateY(196px) scale(1.05);
		transition: transform 0.55s var(--ease-out) 0.08s;
	}

	/* As in the app, the popup appears at once and only its closing is animated. */
	.popup {
		height: 448px;
		opacity: 0;
		transform: translateY(14px);
		visibility: hidden;
		transition:
			opacity 0.085s ease-in,
			transform 0.085s ease-in,
			visibility 0s 0.085s;
	}

	.popup.open {
		opacity: 1;
		transform: none;
		visibility: visible;
		transition: none;
	}

	/* Narrow screens drop columns instead of shrinking the emoji. */
	@container stage (max-width: 435px) {
		.scenery {
			--columns: 8;
		}
	}

	@container stage (max-width: 395px) {
		.scenery {
			--columns: 7;
		}
	}

	@container stage (max-width: 356px) {
		.scenery {
			--columns: 6;
		}
	}

	@container stage (max-width: 317px) {
		.scenery {
			--columns: 5;
		}
	}

	button {
		position: absolute;
		right: 0;
		bottom: 4px;
		display: grid;
		place-items: center;
		width: 36px;
		height: 36px;
		padding: 0;
		border: 1px solid var(--line);
		border-radius: var(--r-full);
		background: var(--white);
		color: var(--muted);
	}

	button:hover {
		color: var(--ink);
	}

	button path {
		fill: currentColor;
	}
</style>
