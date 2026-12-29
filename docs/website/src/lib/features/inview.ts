import type { Attachment } from 'svelte/attachments';

/** Reports whether the element is on screen; `amount` is the visible share that counts. */
export function inView(report: (visible: boolean) => void, amount = 0.4): Attachment {
	return (node) => {
		const observer = new IntersectionObserver(([entry]) => report(entry.isIntersecting), { threshold: amount });
		observer.observe(node);
		return () => observer.disconnect();
	};
}
