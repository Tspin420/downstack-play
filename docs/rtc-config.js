// Default room discovery uses PeerJS Cloud. For deployment options see SETUP.md.
window.DOWNSTACK_RTC = {
  broker: null,
  iceServers: [{ urls: "stun:stun.l.google.com:19302" }],
  // Optional HTTPS endpoint returning {iceServers: [...]} with short-lived TURN credentials.
  iceEndpoint: ""
};
