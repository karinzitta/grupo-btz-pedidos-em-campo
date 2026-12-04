const loginPath = '/auth/login';
const logoutPath = '/auth/logout';
const mePath = '/auth/me';
const candidatePath = '/candidate';
const ordersPath = '/orders';

/// The API asks for the user's Bearer token only on the session and order
/// routes. Everything under /candidate and the login itself take just the key.
bool routeNeedsToken(String path) =>
    !path.startsWith(candidatePath) && path != loginPath;
