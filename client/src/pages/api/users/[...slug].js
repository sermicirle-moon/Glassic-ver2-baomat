export default async function handler(req, res) {
  const targetUrl = `http://server-srv:3000${req.url}`;

  const headers = {};
  if (req.headers.cookie) headers.cookie = req.headers.cookie;
  if (req.headers['content-type']) headers['content-type'] = req.headers['content-type'];

  const fetchOptions = {
    method: req.method,
    headers,
  };

  if (req.method !== 'GET' && req.method !== 'HEAD' && req.body !== undefined) {
    fetchOptions.body = typeof req.body === 'string' ? req.body : JSON.stringify(req.body);
  }

  try {
    const upstream = await fetch(targetUrl, fetchOptions);

    const setCookies = upstream.headers.getSetCookie
      ? upstream.headers.getSetCookie()
      : upstream.headers.get('set-cookie');
    if (setCookies && (Array.isArray(setCookies) ? setCookies.length > 0 : true)) {
      res.setHeader('set-cookie', setCookies);
    }

    const contentType = upstream.headers.get('content-type');
    if (contentType) {
      res.setHeader('content-type', contentType);
    }

    const text = await upstream.text();
    res.status(upstream.status).send(text);
  } catch (err) {
    console.error('API proxy error:', err);
    res.status(502).json({ errors: [{ message: 'Không kết nối được tới server-srv:3000' }] });
  }
}
