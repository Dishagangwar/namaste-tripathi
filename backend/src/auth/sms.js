/**
 * Sends a text message. Three implementations, picked by OTP_MODE:
 *  - fixed:   sends nothing; the code is a known constant (development only)
 *  - console: prints the message to the server log (development)
 *  - twilio:  sends a real SMS through Twilio's REST API
 */
export function createSmsSender(config, { fetchImpl = fetch, log = console.log } = {}) {
  if (config.otp.mode === 'twilio') {
    const { accountSid, authToken, from } = config.twilio;
    return {
      async send(to, body) {
        const response = await fetchImpl(
          `https://api.twilio.com/2010-04-01/Accounts/${accountSid}/Messages.json`,
          {
            method: 'POST',
            headers: {
              Authorization: `Basic ${Buffer.from(`${accountSid}:${authToken}`).toString('base64')}`,
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: new URLSearchParams({ To: to, From: from, Body: body }),
          },
        );
        if (!response.ok) {
          throw new Error(`SMS provider answered ${response.status}`);
        }
      },
    };
  }
  if (config.otp.mode === 'console') {
    return { async send(to, body) { log(`[sms] to ${to}: ${body}`); } };
  }
  return { async send() {} };
}
