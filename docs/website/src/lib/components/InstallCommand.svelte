<script lang="ts">
	import { installCommand } from '../links';

	// A narrow box breaks before the address. The break is soft, so a manual selection stays one command.
	const cut = installCommand.indexOf(' https://');
	const pieces = [installCommand.slice(0, cut), installCommand.slice(cut + 1)];

	let feedback = $state<'idle' | 'copied' | 'failed'>('idle');
	let code = $state<HTMLElement>();
	let timer: ReturnType<typeof setTimeout>;

	async function copy() {
		clearTimeout(timer);
		try {
			await navigator.clipboard.writeText(installCommand);
			feedback = 'copied';
			timer = setTimeout(() => (feedback = 'idle'), 2400);
		} catch {
			// No clipboard access: select the text so one key press finishes the job.
			feedback = 'failed';
			if (code) document.getSelection()?.selectAllChildren(code);
		}
	}
</script>

<div class="install">
	<div class="block">
		<code bind:this={code}><span>{pieces[0]}</span> <span>{pieces[1]}</span></code>
		<button type="button" onclick={copy} aria-label="Copy the install command">
			{feedback === 'copied' ? 'Copied' : 'Copy'}
		</button>
	</div>
	<p role="status">
		{#if feedback === 'failed'}
			Copying was blocked. The command is selected: press Ctrl+C.
		{:else}
			Sets up Super+E for you. On GNOME, log out and back in once.
			{#if feedback === 'copied'}<span class="visually-hidden">Command copied to the clipboard.</span>{/if}
		{/if}
	</p>
</div>

<style>
	.install {
		container-type: inline-size;
	}

	.block {
		display: flex;
		align-items: center;
		gap: 16px;
		padding: 16px 16px 16px 20px;
		border: 1px solid var(--dark-line);
		border-radius: var(--r-m);
		background: var(--dark);
		color: #f4f4f5;
		box-shadow: 0 30px 60px -24px rgb(24 24 27 / 0.5);
	}

	code {
		flex: 1;
		min-width: 0;
		/* The address half is 34 characters of about 0.6em each. */
		font-size: min(0.9375rem, (100cqi - 152px) / 21);
		line-height: 1.8;
	}

	code span {
		display: inline-block;
		white-space: nowrap;
	}

	button {
		flex: none;
		width: 98px;
		height: 48px;
		border: 0;
		border-radius: var(--r-s);
		background: var(--amber-400);
		color: var(--ink);
		font-weight: 650;
		transition: background-color 0.15s ease;
	}

	button:hover {
		background: var(--amber-300);
	}

	.block :focus-visible {
		outline-color: var(--amber-300);
	}

	p {
		margin-top: 12px;
		color: var(--muted);
		font-size: 0.875rem;
	}

	/* Wide enough for all 46 characters on one line. */
	@container (min-width: 520px) {
		code {
			font-size: min(0.9375rem, (100cqi - 152px) / 28.4);
		}
	}

	@container (max-width: 459px) {
		.block {
			flex-direction: column;
			align-items: stretch;
			gap: 10px;
			padding: 12px;
		}

		code {
			padding: 0 4px;
			font-size: min(0.875rem, (100cqi - 34px) / 21);
		}

		button {
			width: auto;
			height: 44px;
		}
	}
</style>
