import { defineEnvVars } from '@sveltejs/kit/env';

export const variables = defineEnvVars({
	PUBLIC_SITE_URL: {
		public: true,
		static: true,
		description: 'Deployed origin, used for canonical and og:image URLs. Optional.',
		schema: (value) => value?.trim().replace(/\/+$/, '') ?? ''
	}
});
