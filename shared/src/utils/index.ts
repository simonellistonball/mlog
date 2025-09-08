export const generateId = (): string => {
  return crypto.randomUUID();
};

export const formatDate = (date: Date): string => {
  return date;
};

export const parseDate = (dateString: string): Date => {
  return new Date(dateString);
};
