<script lang="ts">
	import Wordmark from '../../lib/brand/Wordmark.svelte';
</script>

<svelte:head>
	<title>Page not found · omoji</title>
	<meta name="robots" content="noindex" />
</svelte:head>

<main>
	<a href="/" aria-label="omoji home"><Wordmark height={40} /></a>
	<h1>This page does not exist.</h1>
	<p><a href="/">Go to the omoji home page</a></p>
</main>

<style>
	main {
		min-height: 100svh;
		display: grid;
		place-content: center;
		justify-items: center;
		gap: 20px;
		padding: var(--gutter);
		text-align: center;
	}

	h1 {
		font-size: clamp(1.8rem, 4vw, 2.6rem);
	}
</style>
