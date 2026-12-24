/// 지금 소리가 어느 정도인지 비교 문구. 대략적인 생활 소음 예시(참고용).
String levelLabel(double db) {
  if (db < 30) return '아주 조용한 수준';
  if (db < 40) return '조용한 도서관 수준';
  if (db < 50) return '조용한 사무실 수준';
  if (db < 60) return '보통 대화 수준';
  if (db < 70) return '시끄러운 식당 수준';
  if (db < 80) return '지하철 안 수준';
  if (db < 90) return '공사장 소음 수준';
  return '매우 시끄러운 수준';
}
