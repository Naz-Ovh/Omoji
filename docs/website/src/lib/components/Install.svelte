<script lang="ts">
	import icon from '../assets/omoji-icon.svg';
	import { binaryDownload, installCommand, latestRelease } from '../links';
	import CopyCommand from './CopyCommand.svelte';

	const packages = [
		{ file: '.deb', note: 'Debian, Ubuntu', href: latestRelease },
		{ file: '.rpm', note: 'Fedora, RHEL', href: latestRelease },
		{ file: '.pkg.tar.zst', note: 'Arch', href: latestRelease },
		{ file: '.tar.zst', note: 'tarball', href: latestRelease },
		{ file: '.run', note: 'installer', href: latestRelease },
		{ file: 'amd64 binary', note: 'direct download', href: binaryDownload }
	];
</script>

<section id="install" aria-labelledby="install-title">
	<div class="wrap">
		<img src={icon} alt="" width="104" height="104" loading="lazy" />
		<h2 id="install-title">Install it, then press Super+E.</h2>
		<p class="lead">
			One command downloads the latest release to <code>~/.local/bin/omoji</code> and runs setup. For linux-amd64 on
			Wayland only.
		</p>

		<div class="command">
			<CopyCommand command={installCommand} label="install" />
		</div>

		<h3>Or take a package</h3>
		<ul>
			{#each packages as item (item.file)}
				<li>
					<a href={item.href}>
						<strong>{item.file}</strong>
						<span>{item.note}</span>
					</a>
				</li>
			{/each}
		</ul>

		<p class="uninstall">
			To remove it, run <code class="nowrap">omoji uninstall</code>. Add <code class="nowrap">--purge</code> to delete config, usage history and caches
			too. Distro packages are removed with your package manager.
		</p>
	</div>
</section>

<style>
	section {
		padding-block: 120px 96px;
		background:
			radial-gradient(60% 55% at 12% 100%, rgb(251 191 36 / 0.42), transparent 70%),
			radial-gradient(60% 55% at 88% 100%, rgb(253 224 71 / 0.45), transparent 70%),
			linear-gradient(var(--page), #fffaeb);
		text-align: center;
	}

	.wrap {
		--page-width: 820px;
	}

	img {
		filter: drop-shadow(0 18px 20px rgb(24 24 27 / 0.25));
		rotate: -5deg;
	}

	h2 {
		margin-top: 28px;
		font-size: clamp(2.25rem, 6vw, 4rem);
		letter-spacing: -0.035em;
	}

	.lead {
		max-width: 32rem;
		margin: 20px auto 0;
		color: var(--muted);
	}

	code {
		font-size: 0.88em;
		overflow-wrap: anywhere;
	}

	.nowrap {
		white-space: nowrap;
	}

	.command {
		margin-top: 40px;
	}

	h3 {
		margin-top: 40px;
		font-size: 1.25rem;
	}

	ul {
		display: flex;
		flex-wrap: wrap;
		justify-content: center;
		gap: 10px;
		margin: 20px 0 0;
		padding: 0;
		list-style: none;
	}

	li a {
		display: flex;
		align-items: baseline;
		gap: 8px;
		padding: 9px 18px;
		border: 1px solid rgb(24 24 27 / 0.14);
		border-radius: 99px;
		background: var(--white);
		text-decoration: none;
	}

	li a:hover {
		border-color: var(--ink);
	}

	li strong {
		font-weight: 600;
	}

	li span {
		color: var(--muted);
		font-size: 0.875rem;
	}

	.uninstall {
		max-width: 34rem;
		margin: 44px auto 0;
		color: var(--muted);
		font-size: 0.9375rem;
	}
</style>
