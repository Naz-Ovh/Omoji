<script lang="ts">
	import { repository, site } from '../links';

	const title = 'omoji: the best emoji picker for Linux';
	const description =
		'The best emoji picker for Linux. Press Super+E, type a word, hit Enter. Fast, simple and easy to install on Ubuntu, Debian, Fedora and Arch.';
	const image = `${site}/share.png`;
	const imageAlt = 'omoji, the best emoji picker for Linux, next to its grid of colourful emoji';

	const structured = JSON.stringify({
		'@context': 'https://schema.org',
		'@type': 'SoftwareApplication',
		name: 'omoji',
		description,
		url: `${site}/`,
		image,
		applicationCategory: 'UtilitiesApplication',
		operatingSystem: 'Linux',
		downloadUrl: `${repository}/releases/latest`,
		sameAs: repository,
		offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' }
	});
</script>

<svelte:head>
	<title>{title}</title>
	<meta name="description" content={description} />
	<meta name="robots" content="index, follow, max-image-preview:large" />
	<link rel="canonical" href="{site}/" />

	<meta property="og:type" content="website" />
	<meta property="og:site_name" content="omoji" />
	<meta property="og:locale" content="en_US" />
	<meta property="og:url" content="{site}/" />
	<meta property="og:title" content={title} />
	<meta property="og:description" content={description} />
	<meta property="og:image" content={image} />
	<meta property="og:image:type" content="image/png" />
	<meta property="og:image:width" content="1200" />
	<meta property="og:image:height" content="630" />
	<meta property="og:image:alt" content={imageAlt} />

	<meta name="twitter:card" content="summary_large_image" />
	<meta name="twitter:title" content={title} />
	<meta name="twitter:description" content={description} />
	<meta name="twitter:image" content={image} />
	<meta name="twitter:image:alt" content={imageAlt} />

	<!-- Built from the constants above, so there is nothing to escape. -->
	{@html `<script type="application/ld+json">${structured}</${'script'}>`}
</svelte:head>
