import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CostComparison extends StatelessWidget {
  const CostComparison({super.key, required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    String money(int value) =>
        '${NumberFormat('#,###', 'ko_KR').format(value)}원';
    const examples = [
      ('🍚', '식사', 10000, '끼'),
      ('☕', '커피', 4500, '잔'),
      ('🎬', '영화', 15000, '편'),
    ];
    final affordable = examples.where((item) => amount >= item.$3).toList();

    return Card(
      key: const ValueKey('cost-comparison'),
      color: const Color(0xfff5eadb),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xffe3d2b9)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '구독료의 다른 모습',
              style: TextStyle(
                color: Color(0xff88643e),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              amount > 0
                  ? '${money(amount)}, 구독 말고 여기에 썼다면?'
                  : '이번 달 결제 예정액은 0원이에요',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xff59432d),
                  ),
            ),
            const SizedBox(height: 16),
            if (amount <= 0)
              const Text('다음 결제 일정도 한 번 확인해 보세요.')
            else ...[
              if (affordable.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in affordable)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xfffffbf5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${item.$1} ${item.$2} ${amount ~/ item.$3}${item.$4}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xff59432d),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('각각 살 수 있는 수량이에요. 모두 합친 구성이 아니에요.'),
              ] else
                Text('커피 한 잔(예시 4,500원)까지 ${money(4500 - amount)} 차이예요.'),
              const SizedBox(height: 16),
              const Text(
                '이 구독들, 이번 달에 정말 다 쓰고 있나요?\n'
                '안 쓰는 구독에도 이 돈을 계속 보내고 있진 않나요?',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xff794b32),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '비교용 예시 단가 · 식사 10,000원 / 커피 4,500원 / 영화 15,000원\n'
                '실제 판매 가격과 다를 수 있어요.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xff786b5c),
                      height: 1.4,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
