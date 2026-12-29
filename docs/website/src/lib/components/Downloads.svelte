<script lang="ts">
	import { onMount } from 'svelte';
	import { latest, unresolved, type Download } from '../downloads';

	let files = $state.raw(unresolved);

	onMount(async () => {
		files = await latest();
	});

	const size = (bytes: number) => (bytes < 1e6 ? `${Math.round(bytes / 1e3)} KB` : `${(bytes / 1e6).toFixed(1)} MB`);
	const hint = ({ label, bytes }: Download) => `Download ${label}${bytes ? `, ${size(bytes)}` : ''}`;
</script>

<p>
	Or download it for your system
	<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true">
		<path d="M8 2.5v7.5M4.8 7 8 10.2 11.2 7M3 13.2h10" />
	</svg>
</p>
<ul>
	{#each files as file (file.system)}
		<li>
			<a href={file.url} title={hint(file)}>
				<img src={file.logo} alt="" width="24" height="24" />
				<span class="system">{file.system}</span>
				<span class="label">{file.label}</span>
			</a>
		</li>
	{/each}
</ul>

<style>
	p {
		display: flex;
		align-items: center;
		gap: 7px;
		margin-top: clamp(14px, 2.6vh, 26px);
		font-size: 0.9375rem;
		font-weight: 550;
	}

	/* Four distributions on the first row, three generic files on the second. */
	ul {
		display: grid;
		grid-template-columns: repeat(12, minmax(0, 1fr));
		gap: 8px;
		margin: 10px 0 0;
		padding: 0;
		list-style: none;
	}

	li {
		grid-column: span 4;
	}

	li:nth-child(-n + 4) {
		grid-column: span 3;
	}

	a {
		display: grid;
		grid-template-columns: auto minmax(0, 1fr);
		align-items: center;
		column-gap: 10px;
		padding: 8px 8px 9px 12px;
		border: 1px solid var(--line);
		border-radius: var(--r-m);
		background: var(--white);
		box-shadow: 0 1px 2px rgb(24 24 27 / 0.05);
		line-height: 1.3;
		text-decoration: none;
		transition:
			border-color 0.2s ease,
			background-color 0.2s ease;
	}

	a:hover {
		border-color: var(--amber-400);
		background: #fffbeb;
	}

	a:active {
		background: var(--amber-100);
	}

	img {
		grid-row: span 2;
		transition: transform 0.35s var(--spring);
	}

	a:hover img {
		transform: scale(1.12);
	}

	.system {
		font-size: 0.9375rem;
		font-weight: 600;
	}

	.label {
		color: var(--muted);
		font-size: 0.75rem;
		white-space: nowrap;
	}

	path {
		fill: none;
		stroke: currentColor;
		stroke-width: 1.7;
		stroke-linecap: round;
		stroke-linejoin: round;
	}

	@media (max-width: 520px) {
		li:nth-child(-n + 4) {
			grid-column: span 6;
		}

		li:nth-child(n + 5) a {
			column-gap: 7px;
			padding-inline: 9px 4px;
		}

		li:nth-child(n + 5) img {
			width: 20px;
			height: 20px;
		}

		li:nth-child(n + 5) .system {
			font-size: 0.875rem;
		}
	}
</style>
