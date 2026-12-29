<script lang="ts">
	// What `omoji setup` prints on each desktop; keep in step with src/setup/setup_linux.odin.
	const command = '/home/you/.local/bin/omoji';
	const desktops = [
		{
			name: 'GNOME',
			output: `omoji setup: GNOME shortcut <Super>e -> ${command}\nomoji setup: GNOME extension omoji@omoji installed (log out and back in to load)`
		},
		{ name: 'KDE', output: 'omoji setup: KDE desktop entry and shortcut configured for <Super>e' },
		{
			name: 'Hyprland',
			output: `omoji setup: add this line to Hyprland (~/.config/hypr/hyprland.conf):\n  bind = SUPER, E, exec, ${command}`
		},
		{
			name: 'Sway',
			output: `omoji setup: add this line to Sway (~/.config/sway/config):\n  bindsym $mod+e exec ${command}`
		},
		{
			name: 'Niri',
			output: `omoji setup: add this line to Niri (~/.config/niri/config.kdl):\n  Mod+E { spawn "${command}"; }`
		}
	];

	let current = $state(0);
</script>

<article>
	<h2>At home on your desktop.</h2>
	<div class="picks" role="group" aria-label="Desktop">
		{#each desktops as desktop, i (desktop.name)}
			<button type="button" aria-pressed={i === current} onclick={() => (current = i)}>{desktop.name}</button>
		{/each}
	</div>
	<!-- Every output shares one cell, so the tallest sets the height and switching never moves the page. -->
	<div class="terminal" aria-live="polite">
		{#each desktops as desktop, i (desktop.name)}
			<pre class={{ shown: i === current }}><b>$ omoji setup</b>
{desktop.output}</pre>
		{/each}
	</div>
	<p>Changed your mind? <code>omoji uninstall</code> removes the shortcut, the extension and the binary.</p>
</article>

<style>
	article {
		display: flex;
		flex-direction: column;
		background: var(--dark);
		color: #f4f4f5;
	}

	.picks {
		display: flex;
		flex-wrap: wrap;
		gap: 6px;
		margin: 16px 0 22px -13px;
	}

	button {
		padding: 6px 13px;
		border: 0;
		border-radius: var(--r-full);
		background: transparent;
		color: #a1a1aa;
		font-size: 0.9375rem;
		font-weight: 550;
		transition:
			background-color 0.2s ease,
			color 0.2s ease;
	}

	button:hover {
		color: #fff;
	}

	button[aria-pressed='true'] {
		margin-inline: 13px 0;
		background: var(--amber-400);
		color: var(--ink);
	}

	button:not(:first-child)[aria-pressed='true'] {
		margin-inline: 0;
	}

	.terminal {
		display: grid;
		flex: 1;
		padding: 20px 22px;
		border: 1px solid var(--dark-line);
		border-radius: var(--r-m);
		background: #0f0f11;
	}

	pre {
		grid-area: 1 / 1;
		margin: 0;
		color: #a1a1aa;
		font: 0.875rem/1.75 var(--mono);
		white-space: pre-wrap;
		overflow-wrap: anywhere;
		font-variant-ligatures: none;
		visibility: hidden;
		opacity: 0;
		transition: opacity 0.25s ease;
	}

	.shown {
		visibility: visible;
		opacity: 1;
	}

	p {
		margin-top: 18px;
		color: #a1a1aa;
		font-size: 0.9375rem;
	}

	code {
		color: #f4f4f5;
		font-size: 0.9em;
	}

	b {
		color: #f4f4f5;
		font-weight: 600;
	}
</style>
