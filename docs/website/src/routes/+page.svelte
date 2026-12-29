<script lang="ts">
	import spriteUrl from '../lib/emoji/sprite.webp';
	import Seo from '../lib/components/Seo.svelte';
	import SiteHeader from '../lib/components/SiteHeader.svelte';
	import Intro from '../lib/components/Intro.svelte';
	import Stage from '../lib/stage/Stage.svelte';
	import Features from '../lib/features/Features.svelte';
	import SiteFooter from '../lib/components/SiteFooter.svelte';
</script>

<Seo />

<svelte:head>
	<link rel="preload" as="image" type="image/webp" href={spriteUrl} />
</svelte:head>

<SiteHeader />
<main>
	<div class="screen">
		<div class="split wrap">
			<Intro />
			<Stage />
		</div>
	</div>
	<Features />
</main>
<SiteFooter />

<style>
	/* The first screen; the features peek in below it. */
	.screen {
		display: grid;
		align-items: center;
		grid-template-columns: minmax(0, 1fr);
		min-height: calc(100svh - 76px - 64px);
		overflow-x: clip;
	}

	.split {
		display: grid;
		grid-template-columns: minmax(0, 45fr) minmax(0, 55fr);
		align-items: center;
		gap: clamp(24px, 3vw, 56px);
		padding-block: 8px 44px;
	}

	@media (max-width: 899px) {
		.screen {
			display: block;
		}

		.split {
			grid-template-columns: minmax(0, 1fr);
			gap: 40px;
			padding-block: 12px 36px;
		}
	}
</style>
