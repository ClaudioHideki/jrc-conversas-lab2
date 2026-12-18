# Reuse native authorized ID relations only within one timeline SQL statement.
# Definitions contain live predicates, never a cached list of permitted IDs.
class JrcCustomers::TimelineQuery
  def initialize
    @sources = {}
  end

  def ids(relation)
    source = relation.reselect(relation.klass.arel_table[:id]).reorder(nil)
    table, = @sources[source.to_sql] ||= [Arel::Table.new("customer_timeline_source_#{@sources.length}"), source.arel.ast]
    table.project(table[:id])
  end

  def apply(relation)
    statement = relation.reselect(relation.klass.arel_table[:id]).arel
    definitions = @sources.values.map do |table, source|
      Arel::Nodes::Cte.new(table.name, Arel::Nodes::Grouping.new(source), materialized: true)
    end
    statement.with(*definitions)
    relation.klass.where(relation.klass.arel_table[:id].in(statement))
  end
end
