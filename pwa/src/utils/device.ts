// Generate or retrieve a unique device ID
export function getDeviceId(): string {
  const KEY = 'mlog-device-id';
  let deviceId = localStorage.getItem(KEY);
  
  if (!deviceId) {
    // Generate a new device ID
    deviceId = `device-${Date.now()}-${Math.random().toString(36).substring(2, 15)}`;
    localStorage.setItem(KEY, deviceId);
  }
  
  return deviceId;
}

// Get device information
export function getDeviceInfo() {
  return {
    userAgent: navigator.userAgent,
    platform: navigator.platform,
    language: navigator.language,
    screenResolution: `${window.screen.width}x${window.screen.height}`,
    viewport: `${window.innerWidth}x${window.innerHeight}`,
    timezone: Intl.DateTimeFormat().resolvedOptions().timeZone,
  };
}