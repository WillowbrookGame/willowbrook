// Keep the wire small and deny arbitrary color strings.
export const housePaintIds=Object.freeze(['default','sage','sky','peach','butter','slate']);
export const isHousePaint=value=>housePaintIds.includes(value);
export const normalizedHousePaint=value=>isHousePaint(value)?value:'default';
