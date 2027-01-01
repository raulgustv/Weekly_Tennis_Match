import { Resend } from 'resend';

let resendInstance = null;

export const getResend = () => {
  if (process.env.MTC_LOCAL_TEST === '1' && process.env.NODE_ENV === 'development') {
    return { emails: { send: async () => ({ data: { id: 'local-test' }, error: null }) } };
  }
  if (!resendInstance) {
    if (!process.env.RESEND_API_KEY) {
      throw new Error('RESEND_API_KEY is missing');
    }

    resendInstance = new Resend(process.env.RESEND_API_KEY);
  }

  return resendInstance;
};
