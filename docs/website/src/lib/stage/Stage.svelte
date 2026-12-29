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
		inserts the selection. Ctrl+Enter collects several emoji, and Shift+Enter picks a skin tone.
	</p>

	<div class="scenery" aria-hidden="true" inert>
		<Backdrop />
		<div class="rig">
			<div class={['message', { resting: !director.picker.open }]}>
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
		--column: calc(356px * var(--rig, 1));
		position: relative;
		container: stage / inline-size;
	}

	.paused {
		--play-state: paused;
	}

	.scenery {
		position: relative;
		display: grid;
		justify-items: center;
		user-select: none;
	}

	.rig {
		position: relative;
		display: grid;
		gap: 10px;
		width: min(356px, 100%);
		zoom: var(--rig, 1);
	}

	/* With the picker closed the field rests mid-stage, and rises to make room as it opens. */
	.message {
		position: relative;
		z-index: 1;
		transition: transform 0.55s var(--ease-out);
	}

	.message.resting {
		transform: translateY(148px) scale(1.05);
		transition-delay: 0.08s;
	}

	.popup {
		margin-bottom: 12px;
		border-radius: var(--r-m);
		box-shadow: 0 30px 60px -24px rgb(24 24 27 / 0.5);
		transform-origin: 50% 0;
		opacity: 0;
		transform: translateY(-14px) scale(0.93);
		visibility: hidden;
		transition:
			opacity 0.2s ease,
			transform 0.24s ease,
			visibility 0s 0.24s;
	}

	.popup.open {
		opacity: 1;
		transform: none;
		visibility: visible;
		transition:
			opacity 0.2s ease 0.1s,
			transform 0.5s var(--spring) 0.1s,
			visibility 0s 0.1s;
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
