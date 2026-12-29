<script lang="ts">
	let { command, label }: { command: string; label: string } = $props();

	// Long URLs may wrap after a slash, never inside a word.
	let pieces = $derived(command.split(/(?<=\/)(?!\/)/));

	let feedback = $state<'idle' | 'copied' | 'failed'>('idle');
	let code = $state<HTMLElement>();
	let timer: ReturnType<typeof setTimeout>;

	async function copy() {
		clearTimeout(timer);
		try {
			await navigator.clipboard.writeText(command);
			feedback = 'copied';
			timer = setTimeout(() => (feedback = 'idle'), 2400);
		} catch {
			// No clipboard access: select the text so one key press finishes the job.
			feedback = 'failed';
			if (code) document.getSelection()?.selectAllChildren(code);
		}
	}
</script>

<div class="block">
	<pre><code bind:this={code}>{#each pieces as piece, i (i)}{piece}<wbr />{/each}</code></pre>
	<button type="button" onclick={copy} aria-label="Copy the {label} command">
		{feedback === 'copied' ? 'Copied' : 'Copy'}
	</button>
</div>
<p class="feedback" role="status">
	{#if feedback === 'failed'}
		Copying was blocked. The command is selected: press Ctrl+C.
	{:else if feedback === 'copied'}
		<span class="visually-hidden">Command copied to the clipboard.</span>
	{/if}
</p>

<style>
	.block {
		display: flex;
		align-items: center;
		gap: 14px;
		padding: 14px 14px 14px 24px;
		border-radius: 18px;
		background: var(--ink);
		color: #f4f4f5;
		box-shadow: 0 30px 60px -30px rgb(24 24 27 / 0.6);
		text-align: left;
	}

	pre {
		flex: 1;
		min-width: 0;
		margin: 0;
		font-size: 0.8125rem;
		line-height: 1.7;
		white-space: pre-wrap;
		overflow-wrap: anywhere;
	}

	button {
		flex: none;
		min-width: 92px;
		padding: 10px 18px;
		border: 0;
		border-radius: 10px;
		background: var(--amber-400);
		color: var(--ink);
		font-weight: 600;
		font-size: 0.9375rem;
	}

	button:hover {
		background: var(--amber-300);
	}

	.block :focus-visible {
		outline-color: var(--amber-300);
	}

	.feedback {
		min-height: 1.6em;
		margin-top: 8px;
		color: var(--muted);
		font-size: 0.875rem;
		text-align: center;
	}

	@media (max-width: 520px) {
		.block {
			flex-direction: column;
			align-items: stretch;
			padding: 18px 14px 14px;
		}

		pre {
			padding-inline: 4px;
		}
	}
</style>
