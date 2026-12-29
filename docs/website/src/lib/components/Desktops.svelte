<script lang="ts">
	const others = ['KDE', 'Hyprland', 'Sway', 'Niri'];
</script>

<section class="wrap" aria-labelledby="desktops-title">
	<h2 id="desktops-title">One setup command for your desktop.</h2>
	<p class="lead">The installer runs <code>omoji setup</code> for you. What it does depends on where you are.</p>

	<div class="split">
		<div class="gnome">
			<h3>GNOME</h3>
			<ul>
				<li>Binds <strong>Super+E</strong> to the picker.</li>
				<li>Installs the <code>omoji@omoji</code> Shell extension, for direct emoji insertion and snappy popup transitions.</li>
				<li>Log out and back in once, so GNOME Shell loads it.</li>
			</ul>
		</div>

		<div class="others">
			<ul class="names">
				{#each others as name (name)}
					<li>{name}</li>
				{/each}
			</ul>
			<p>
				<code>omoji setup</code> configures the keybinding, or prints a ready-to-paste snippet for your desktop.
			</p>
			<p class="undo">To undo it: <code>omoji setup --remove</code></p>
		</div>
	</div>
</section>

<style>
	section {
		padding-block: 120px;
	}

	h2 {
		max-width: 11em;
	}

	.lead {
		max-width: 34rem;
		margin-top: 20px;
		color: var(--muted);
	}

	.split {
		display: grid;
		grid-template-columns: minmax(0, 6fr) minmax(0, 5fr);
		gap: 56px;
		margin-top: 52px;
	}

	.gnome {
		padding: clamp(24px, 4vw, 44px);
		border-radius: 28px;
		background: var(--amber-100);
	}

	h3 {
		font-size: 2rem;
	}

	.gnome ul {
		margin: 22px 0 0;
		padding: 0;
		list-style: none;
	}

	.gnome li {
		padding-block: 14px;
		border-top: 1px solid rgb(180 83 9 / 0.22);
	}

	code {
		font-size: 0.88em;
		overflow-wrap: anywhere;
	}

	.others {
		align-self: center;
	}

	.names {
		display: flex;
		flex-wrap: wrap;
		gap: 4px 24px;
		margin: 0 0 22px;
		padding: 0;
		list-style: none;
		font-size: clamp(1.75rem, 3vw, 2.4rem);
		font-weight: 550;
		letter-spacing: -0.03em;
		line-height: 1.2;
	}

	.others p {
		max-width: 26rem;
		color: var(--muted);
	}

	.others .undo {
		margin-top: 18px;
		font-size: 0.9375rem;
	}

	@media (max-width: 820px) {
		section {
			padding-block: 84px;
		}

		.split {
			grid-template-columns: minmax(0, 1fr);
			gap: 40px;
		}
	}
</style>
