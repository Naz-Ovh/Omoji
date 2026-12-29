<script lang="ts">
	import { latestRelease, repository } from '../links';
</script>

<footer class="wrap">
	<p>For Linux on Wayland, amd64. GNOME, KDE, Hyprland, Sway, Niri.</p>
	<nav aria-label="Project">
		<a href={latestRelease}>Releases</a>
		<a href="{repository}#uninstall">Uninstall</a>
		<a href="https://odin-lang.org">Written in Odin</a>
	</nav>
</footer>

<style>
	footer {
		position: relative;
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		justify-content: space-between;
		gap: 6px 24px;
		padding-block: 16px;
		border-top: 1px solid var(--line);
		color: var(--muted);
		font-size: 0.8125rem;
	}

	nav {
		display: flex;
		flex-wrap: wrap;
		gap: 22px;
	}

	a {
		text-decoration: none;
	}

	a:hover {
		color: var(--ink);
		text-decoration: underline;
	}
</style>
