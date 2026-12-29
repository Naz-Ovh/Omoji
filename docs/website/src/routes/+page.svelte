<script lang="ts">
	import { PUBLIC_SITE_URL } from '$app/env/public';
	import spriteUrl from '../lib/emoji/sprite.webp';
	import SiteHeader from '../lib/components/SiteHeader.svelte';
	import Hero from '../lib/components/Hero.svelte';
	import DemoFrame from '../lib/demo/DemoFrame.svelte';
	import Shortcuts from '../lib/components/Shortcuts.svelte';
	import Speed from '../lib/components/Speed.svelte';
	import Desktops from '../lib/components/Desktops.svelte';
	import Install from '../lib/components/Install.svelte';
	import SiteFooter from '../lib/components/SiteFooter.svelte';

	const title = 'omoji · Easy emoji picker for Wayland';
	const description =
		'A keyboard-driven emoji picker for Linux and Wayland. Press Super+E, search, hit Enter. No background daemon.';
</script>

<svelte:head>
	<title>{title}</title>
	<meta name="description" content={description} />
	<meta property="og:type" content="website" />
	<meta property="og:title" content={title} />
	<meta property="og:description" content={description} />
	{#if PUBLIC_SITE_URL}
		<link rel="canonical" href="{PUBLIC_SITE_URL}/" />
		<meta property="og:url" content="{PUBLIC_SITE_URL}/" />
		<meta property="og:image" content="{PUBLIC_SITE_URL}/og.png" />
		<meta property="og:image:width" content="1200" />
		<meta property="og:image:height" content="630" />
		<meta name="twitter:card" content="summary_large_image" />
	{/if}
	<link rel="preload" as="image" type="image/webp" href={spriteUrl} />
</svelte:head>

<SiteHeader />
<main>
	<Hero />
	<DemoFrame />
	<Shortcuts />
	<Speed />
	<Desktops />
	<Install />
</main>
<SiteFooter />
