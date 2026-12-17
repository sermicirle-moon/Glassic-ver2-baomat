import axios from 'axios';

export default ({ req }) => {
  if (typeof window === 'undefined') {
    return axios.create({
      baseURL: 'http://server-srv:3000',
      headers: {
        ...req.headers,
        Host: 'glassic.dev'
      }
    });
  } else {
    return axios.create({
      baseURL: '/'
    });
  }
};

