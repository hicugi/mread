export const HOST_KEY = "host";

export const getHost = () => localStorage.getItem(HOST_KEY);
export const setHost = (value) => {
  api.host = value;
}

export const api = {
  host: location.origin.replace(location.port, 3080),

  request(pathname, options = {}) {
    if (options.headers === undefined) {
      options.headers = {};
    }

    const url = `${this.host}${pathname}`;
    return fetch(url, options).then((r) => r.json());
  },

  get(pathname) {
    return this.request(pathname);
  },

  post(pathname, body = {}) {
    return this.request(pathname, { method: "POST", body });
  },

  delete(pathname) {
    return this.request(pathname, { method: "DELETE" });
  },

  active(url, callback) {
    const fullUrl = `${this.host}${url}`;
    const events = new EventSource(fullUrl);

    events.onmessage = (event) => {
      const data = JSON.parse(event.data);
      callback(data);
    };
    events.onerror = () => {
      events.close();
    };

    return () => {
      events.close();
    }
  }
}

