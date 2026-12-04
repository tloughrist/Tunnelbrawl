# Generated display names for demo players. Visitors never type names, so there
# is no free text for anyone to abuse.
module DwarfName
  FIRST = %w[
    Brokk Durin Thrain Hilda Bruni Gerda Torvald Sigrun Orla Balin Dagny Fenna
    Grimm Helga Ingrid Korin Magni Nyra Oskar Runa Sten Thyra Ulfa Vigdis
  ].freeze
  EPITHET = %w[
    Ironbeard Stonefist Deepdelve Coalbrow Gemcutter Anvilhand Copperpick
    Granitejaw Lodefinder Flintheart Ashbraid Silvervein
  ].freeze

  # A random name, avoiding any in +taken+ (e.g. the other clans in the same demo).
  def self.generate(taken = [])
    20.times do
      name = "#{FIRST.sample} #{EPITHET.sample}"
      return name unless taken.include?(name)
    end
    "#{FIRST.sample} #{EPITHET.sample} #{rand(2..99)}"
  end
end
