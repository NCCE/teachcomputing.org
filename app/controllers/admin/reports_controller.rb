module Admin
  class ReportsController < Admin::ApplicationController
    def index
      @programmes = [Programme.primary_certificate, Programme.secondary_certificate, Programme.i_belong]
    end

    def by_programme
      @programme = Programme.find(params[:programme_id])
    end

    def report_results
      @programme = Programme.find(params[:programme_id])
      if params[:query]
        groups = if query_params[:programme_activity_groupings]
          query_params[:programme_activity_groupings].compact.map { ProgrammeActivityGrouping.find(_1) }
        else
          []
        end
        @users = Programmes::ProgressQuery.new(
          @programme,
          query_params[:state].to_sym,
          query_params[:enrolled] == "1",
          groups
        ).call
      else
        redirect_to by_programme_admin_reports_path(programme_id: @programme.id)
      end
    end

    # D365 contact IDs of users with certificate activity, for the STEM Learning
    # cleanse team to remove from their anonymise list before each run.
    # The HTML page shows the summary to check the file against, and links to
    # the CSV, which runs only the one query for the contact IDs.
    def cleanse_exclusions
      respond_to do |format|
        format.html { @summary = Cleanse::CertificateUserList.summary }
        format.csv do
          result = Cleanse::CertificateUserList.call
          send_data result.to_csv, filename: result.file_name, type: "text/csv"
        end
      end
    end

    private

    def query_params
      params.require(:query).permit(:enrolled, :state, programme_activity_groupings: [])
    end
  end
end
