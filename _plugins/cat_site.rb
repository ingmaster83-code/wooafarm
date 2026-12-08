# frozen_string_literal: true
# 우아농기계: 농기계 종류 × 지역 목록 페이지
require_relative 'cat_pages'

module WooaCatSite
  KINDS = {
    '전체' => ['all', '농기계 임대사업소', nil],
    '트랙터' => ['tractor', '트랙터 임대사업소', /트랙터/],
    '경운기' => ['cultivator', '경운기 임대사업소', /경운기/],
    '관리기' => ['tiller', '관리기 임대사업소', /관리기/],
    '수확기' => ['harvester', '땅속작물 수확기 임대사업소', /수확기/],
    '탈곡기' => ['thresher', '탈곡기 임대사업소', /탈곡/],
    '이앙기' => ['transplanter', '이앙기 임대사업소', /이앙/],
    '콤바인' => ['combine', '콤바인 임대사업소', /콤바인/],
    '파종기' => ['seeder', '파종기 임대사업소', /파종/],
    '파쇄기' => ['shredder', '파쇄기 임대사업소', /파쇄/],
    '방제기' => ['sprayer', '방제기 임대사업소', /방제|살포/]
  }.freeze

  def self.rows(site, file)
    path = File.join(site.source, file)
    File.exist?(path) ? JSON.parse(File.read(path, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? } : []
  end

  def self.facts(lines)
    lines.empty? ? '' : %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
  end

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      items = WooaCatSite.rows(site, '_rawdata/offices.json').map do |r|
        eq = Array(r['equipment']).select { |e| e['count'].to_i.positive? }
        labels = eq.map { |e| e['label'].to_s }
        cats = ['전체'] + KINDS.filter_map { |k, (_, _, rx)| k if rx && labels.any? { |l| l =~ rx } }
        { name: r['officeName'], url: "/office/#{r['slug']}/", cats: cats, sido: r['doShort'], city: r['sigungu'].to_s,
          dong: '', addr: r['addr'], phone: r['tel'].to_s, sub: r['sigungu'].to_s,
          extra: eq.first(6).map { |e| "#{e['label']} #{e['count']}대" }.join(' · '), eq: eq }
      end
      return if items.empty?

      builder = WooaCat::Builder.new(site, items, conf)
      n = builder.build
      site.pages.each do |page|
        next unless page.data['layout'].to_s.end_with?('region')

        sido = page.data['do_name'] || page.data['region'] || page.data['doShort']
        page.data['catLinks'] = builder.links_for(sido) if sido
      end
      Jekyll.logger.info 'CatGenerator:', "분류×지역 페이지 #{n}개"
    end

    private

    def conf
      {
        slugs: KINDS.to_h { |c, v| [c, v[0]] },
        labels: KINDS.to_h { |c, v| [c, v[1]] },
        title_tail: '임대 사업소·보유 대수',
        index_title: '농기계 종류별 임대사업소 찾기',
        index_lead: '트랙터, 경운기, 관리기처럼 필요한 농기계를 고르면 보유한 임대사업소를 지역별로 볼 수 있습니다.',
        source: '전국농기계임대정보표준데이터 기준입니다. 보유 대수는 등록 시점 값이며, 임대 가능 여부와 요금은 사업소에 확인하세요.',
        stats: method(:stats),
        faq: [
          ['농기계는 누구나 빌릴 수 있나요?', '대부분 해당 지역 농업인을 대상으로 합니다. 신청 자격과 서류는 사업소에 확인하세요.'],
          ['예약은 언제 해야 하나요?', '농번기에는 수요가 몰리므로 미리 예약하는 것이 좋습니다.']
        ]
      }
    end

    def stats(list, kind)
      total = Hash.new(0)
      list.each { |i| i[:eq].each { |e| total[e['label']] += e['count'].to_i } }
      rx = KINDS[kind][2]
      total.select! { |l, _| l =~ rx } if rx
      lines = []
      lines << "보유 대수 합계: #{total.sort_by { |_, n| -n }.first(6).map { |l, n| "#{l} #{WooaHub.comma(n)}대" }.join(', ')}" unless total.empty?
      WooaCatSite.facts(lines)
    end
  end
end
